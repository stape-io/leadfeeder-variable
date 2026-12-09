const sendHttpRequest = require('sendHttpRequest');
const getRemoteAddress = require('getRemoteAddress');
const getEventData = require('getEventData');
const encodeUriComponent = require('encodeUriComponent');
const templateDataStorage = require('templateDataStorage');
const sha256Sync = require('sha256Sync');
const getTimestampMillis = require('getTimestampMillis');
const makeInteger = require('makeInteger');
const makeString = require('makeString');
const logToConsole = require('logToConsole');
const JSON = require('JSON');
const Object = require('Object');

// Variables created before this field existed have no apiType and keep the legacy behaviour.
const apiType = data.apiType === 'v1' ? 'v1' : 'legacy';
const outputFormat = apiType === 'v1' ? (data.outputFormat || 'simplified') : 'raw';
const accountId = data.accountId ? makeString(data.accountId).trim() : '';
const ip = normalizeIp(data.ip || getEventData('ip_override') || getRemoteAddress());

const trace = {
  ip: ip,
  api_type: apiType,
  output_format: outputFormat,
  only_companies: data.onlyCompanies === true,
  json_parse_key: data.jsonParseKey ? makeString(data.jsonParseKeyName) : null,
  store_response: data.storeResponse === true,
  cache_hit: false,
  http_status: null,
  company_type_seen: null,
  step: 'start',
  messages: []
};

if (!ip) return done(undefined, trace, 'no_ip', 'No IP address available – request skipped.');
if (isPrivateIp(ip)) return done(undefined, trace, 'private_ip', 'Private/loopback IP – request skipped.');
if (apiType === 'v1' && !accountId) return done(undefined, trace, 'no_account_id', 'Account ID missing – the Leadfeeder API v1 requires account_id.');

const cacheTtlMs = makeInteger(data.cacheTtlMinutes || 0) * 60000;
const cacheKey = 'lf_' + sha256Sync(apiType + '|' + accountId + '|' + ip + '|' + outputFormat + '|' + data.apiKey);

if (data.storeResponse && !data.bypassCache) {
  const cached = templateDataStorage.getItemCopy(cacheKey);
  if (cached && (cacheTtlMs <= 0 || getTimestampMillis() - cached.t < cacheTtlMs)) {
    trace.cache_hit = true;
    return finalize(cached.v, apiType, trace);
  }
}

let url;
if (apiType === 'v1') {
  url = 'https://api.leadfeeder.com/v1/ip/enrich?ip=' + encodeUriComponent(ip) + '&account_id=' + encodeUriComponent(accountId);
} else {
  url = 'https://api.lf-discover.com/companies?ip=' + encodeUriComponent(ip);
}

const requestOptions = {
  headers: {
    'Accept': 'application/json',
    'User-Agent': 'Stape',
    'X-Api-Key': data.apiKey
  },
  method: 'GET',
  timeout: makeInteger(data.timeout) > 0 ? makeInteger(data.timeout) : 5000
};

trace.step = 'request';
return sendHttpRequest(url, requestOptions).then(function (response) {
  trace.http_status = response.statusCode;

  if (response.statusCode === 200) {
    const body = JSON.parse(response.body);
    if (!body) return done(undefined, trace, 'invalid_json', 'Response body is not valid JSON.');
    const formatted = outputFormat === 'simplified' ? simplify(body, ip) : body;
    store(cacheKey, formatted);
    return finalize(formatted, apiType, trace);
  }

  // Legacy API answers 404 when no company is known for the IP.
  if (apiType === 'legacy' && response.statusCode === 404) {
    store(cacheKey, null);
    return done(undefined, trace, 'legacy_no_match', 'Legacy API: no company for this IP.');
  }

  // Errors (400/401/403/429/5xx) are never cached and never returned as data.
  return done(undefined, trace, 'http_error', 'HTTP ' + response.statusCode + ' – ' + describeError(response.body));
}, function (error) {
  return done(undefined, trace, 'request_failed', 'Request failed – ' + (error && error.reason ? error.reason : 'unknown reason'));
});

// Helper functions only use their arguments, `data` and the required APIs.
function store(key, value) {
  if (!data.storeResponse) return;
  templateDataStorage.setItemCopy(key, { t: getTimestampMillis(), v: value });
}

function finalize(value, type, tr) {
  if (value === null || value === undefined) {
    return done(undefined, tr, 'empty_result', 'No result for this IP.');
  }

  let result = value;

  if (type === 'v1' && data.onlyCompanies === true) {
    const companyType = getCompanyType(value);
    tr.company_type_seen = companyType === undefined ? 'undefined' : companyType;
    if (companyType !== 'company') {
      return done(undefined, tr, 'filtered', 'Filtered out – company_type is ' + tr.company_type_seen + '.');
    }
  }

  if (data.jsonParseKey === true) {
    result = getByKey(data.jsonParseKeyName, value);
    if (result === undefined) {
      return done(undefined, tr, 'key_not_found', keyNotFoundMessage(makeString(data.jsonParseKeyName), value, tr.output_format));
    }
  }

  return done(result, tr, 'ok', null);
}

// Single exit point: returns the value, or the trace object when debug output is enabled.
function done(result, tr, step, message) {
  tr.step = step;
  if (message) {
    tr.messages.push(message);
    if (!data.debugOutput) logToConsole('[Leadfeeder IP-Enrich] ' + message);
  }
  if (data.debugOutput) {
    tr.result = result === undefined ? 'undefined' : result;
    return tr;
  }
  return result;
}

// Explains a missing key and lists the top-level fields that do exist.
function keyNotFoundMessage(key, value, format) {
  let message = 'Key ' + key + ' not found in result.';
  if (format === 'simplified' && key.indexOf('.') > -1) {
    message += ' Output format is Simplified (flat object) – use a field name without dots, e.g. company_name, or switch the output format to Raw.';
  }
  if (value && typeof value === 'object') {
    message += ' Available fields: ' + Object.keys(value).join(', ') + '.';
  }
  return message;
}

// Works for both output formats (flat object or raw JSON:API response).
function getCompanyType(value) {
  if (value.company_type) return value.company_type;
  if (value.data && value.data.attributes) return value.data.attributes.company_type;
  return undefined;
}

function simplify(body, requestIp) {
  const d = body.data;
  if (!d) return null;
  const a = d.attributes || {};
  const rel = d.relationships || {};
  const company = rel.company || null;
  const ca = company && company.attributes ? company.attributes : {};
  const address = ca.address || {};
  const network = rel.network || null;
  const location = a.location && a.location.attributes ? a.location.attributes : {};

  return {
    ip_address: a.ip_address || requestIp,
    company_type: a.company_type || null,
    is_company: a.company_type === 'company',
    confidence_score: a.confidence_score || null,
    company_id: company ? company.id : null,
    company_name: ca.name || null,
    company_url: ca.url || null,
    company_domain: getDomain(ca.url),
    company_country_code: address.country_code || null,
    company_city: address.city || null,
    company_employee_range: ca.employee_range || null,
    company_employee_count: ca.employee_count || null,
    company_industries: ca.industries || null,
    network_name: network && network.attributes ? network.attributes.name : null,
    location_city: location.city || null,
    location_region: location.region || null,
    location_country_code: location.country_code || null,
    request_id: body.meta ? body.meta.request_id : null
  };
}

function getByKey(path, obj) {
  if (!path) return obj;
  const parts = makeString(path).split('.');
  let current = obj;
  for (let i = 0; i < parts.length; i++) {
    if (current === null || current === undefined) return undefined;
    current = current[parts[i]];
  }
  return current === null ? undefined : current;
}

function getDomain(url) {
  if (!url) return null;
  let host = makeString(url);
  const protocolEnd = host.indexOf('://');
  if (protocolEnd > -1) host = host.substring(protocolEnd + 3);
  host = host.split('/')[0].split('?')[0].split('#')[0].split(':')[0].toLowerCase();
  if (host.indexOf('www.') === 0) host = host.substring(4);
  return host || null;
}

function normalizeIp(value) {
  if (!value) return '';
  let s = makeString(value).trim();
  if (s.indexOf(',') > -1) s = s.split(',')[0].trim();
  if (s.charAt(0) === '[' && s.indexOf(']') > 0) s = s.substring(1, s.indexOf(']'));
  return s;
}

function isPrivateIp(value) {
  const s = value.toLowerCase();
  if (s === '::1' || s === '0.0.0.0') return true;
  if (s.indexOf('127.') === 0 || s.indexOf('10.') === 0 || s.indexOf('192.168.') === 0 || s.indexOf('169.254.') === 0) return true;
  if (s.indexOf('fc') === 0 || s.indexOf('fd') === 0 || s.indexOf('fe80:') === 0) return true;
  if (s.indexOf('172.') === 0) {
    const octet = makeInteger(s.split('.')[1]);
    return octet >= 16 && octet <= 31;
  }
  return false;
}

function describeError(rawBody) {
  const body = rawBody ? JSON.parse(rawBody) : undefined;
  if (body && body.errors && body.errors.length) {
    return (body.errors[0].code || '') + ': ' + (body.errors[0].title || '');
  }
  if (body && body.message) return body.message;
  return 'no error details';
}
