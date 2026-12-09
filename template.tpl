___TERMS_OF_SERVICE___

By creating or modifying this file you agree to Google Tag Manager's Community
Template Gallery Developer Terms of Service available at
https://developers.google.com/tag-manager/gallery-tos (or such other URL as
Google may provide), as modified from time to time.

___INFO___

{
  "type": "MACRO",
  "id": "cvt_temp_public_id",
  "version": 1,
  "securityGroups": [],
  "displayName": "Leadfeeder IP-Enrich",
  "description": "Enriches an IPv4/IPv6 address with company data via the Leadfeeder API v1 (api.leadfeeder.com, API key + Account ID). Legacy IP-Enrich API still selectable.",
  "containerContexts": [
    "SERVER"
  ]
}


___TEMPLATE_PARAMETERS___

[
  {
    "type": "RADIO",
    "name": "apiType",
    "displayName": "API",
    "simpleValueType": true,
    "defaultValue": "v1",
    "radioItems": [
      {
        "value": "v1",
        "displayValue": "Leadfeeder API v1 (api.leadfeeder.com/v1/ip/enrich) – recommended"
      },
      {
        "value": "legacy",
        "displayValue": "Legacy IP-Enrich API (api.lf-discover.com) – existing keys only"
      }
    ]
  },
  {
    "type": "TEXT",
    "name": "apiKey",
    "displayName": "API Key",
    "simpleValueType": true,
    "valueValidators": [
      {
        "type": "NON_EMPTY"
      }
    ],
    "help": "Leadfeeder → Settings → Personal → API Keys. Sent as X-Api-Key header. Requires an active IP Enrich subscription."
  },
  {
    "type": "TEXT",
    "name": "accountId",
    "displayName": "Account ID",
    "simpleValueType": true,
    "valueValidators": [
      {
        "type": "NON_EMPTY"
      }
    ],
    "enablingConditions": [
      {
        "paramName": "apiType",
        "paramValue": "v1",
        "type": "EQUALS"
      }
    ],
    "help": "Required by the API v1 (query parameter account_id). Find it via GET https://api.leadfeeder.com/v1/accounts with your API key."
  },
  {
    "type": "TEXT",
    "name": "ip",
    "displayName": "IP address",
    "simpleValueType": true,
    "help": "Optional. If empty, event data ip_override is used, then the IP of the incoming request. Private/loopback IPs are skipped."
  },
  {
    "type": "SELECT",
    "name": "outputFormat",
    "displayName": "Output format",
    "simpleValueType": true,
    "defaultValue": "simplified",
    "selectItems": [
      {
        "value": "simplified",
        "displayValue": "Simplified – flat object (company_name, company_domain, company_type, …)"
      },
      {
        "value": "raw",
        "displayValue": "Raw – full API response (JSON:API, nested paths)"
      }
    ],
    "enablingConditions": [
      {
        "paramName": "apiType",
        "paramValue": "v1",
        "type": "EQUALS"
      }
    ]
  },
  {
    "type": "CHECKBOX",
    "name": "onlyCompanies",
    "checkboxText": "Return value only for company matches (company_type = company)",
    "simpleValueType": true,
    "enablingConditions": [
      {
        "paramName": "apiType",
        "paramValue": "v1",
        "type": "EQUALS"
      }
    ],
    "help": "Shared networks (ISPs, mobile carriers, universities, …) return undefined. Leadfeeder only counts company_type = company as a successful match."
  },
  {
    "type": "CHECKBOX",
    "name": "jsonParseKey",
    "checkboxText": "Return a single field instead of the whole object",
    "simpleValueType": true,
    "subParams": [
      {
        "type": "TEXT",
        "name": "jsonParseKeyName",
        "displayName": "Field name",
        "simpleValueType": true,
        "valueHint": "company_name",
        "valueValidators": [
          {
            "type": "NON_EMPTY"
          }
        ],
        "enablingConditions": [
          {
            "paramName": "jsonParseKey",
            "paramValue": true,
            "type": "EQUALS"
          }
        ],
        "help": "Must match the output format. Simplified (default): flat field name without dots – company_name, company_domain, company_id, company_type, confidence_score, location_country_code. Raw: full path, e.g. data.relationships.company.attributes.name. Legacy API: e.g. company.domain"
      }
    ],
    "help": "Returns only the given field. Unknown fields return undefined; with Debug output enabled the available fields are listed."
  },
  {
    "type": "GROUP",
    "name": "advanced",
    "displayName": "Advanced",
    "groupStyle": "ZIPPY_CLOSED",
    "subParams": [
      {
        "type": "CHECKBOX",
        "name": "storeResponse",
        "checkboxText": "Store response in cache",
        "simpleValueType": true,
        "help": "Caches successful lookups (incl. no-match results) per server instance in Template Storage. Error responses are never cached.",
        "subParams": [
          {
            "type": "TEXT",
            "name": "cacheTtlMinutes",
            "displayName": "Cache lifetime (minutes, 0 = unlimited)",
            "simpleValueType": true,
            "defaultValue": "1440",
            "valueValidators": [
              {
                "type": "NON_NEGATIVE_NUMBER"
              }
            ],
            "enablingConditions": [
              {
                "paramName": "storeResponse",
                "paramValue": true,
                "type": "EQUALS"
              }
            ]
          }
        ]
      },
      {
        "type": "TEXT",
        "name": "timeout",
        "displayName": "Request timeout (ms)",
        "simpleValueType": true,
        "defaultValue": "5000",
        "valueValidators": [
          {
            "type": "POSITIVE_NUMBER"
          }
        ]
      },
      {
        "type": "CHECKBOX",
        "name": "bypassCache",
        "checkboxText": "Bypass cache for reading (always call the API)",
        "simpleValueType": true,
        "help": "For testing only. Responses are still written to the cache when caching is enabled."
      },
      {
        "type": "CHECKBOX",
        "name": "debugOutput",
        "checkboxText": "Debug output (return diagnostics object instead of the value)",
        "simpleValueType": true,
        "help": "For Preview only – never publish with this enabled. Returns template_version, cache_hit, http_status, company_type_seen, step, messages and result."
      }
    ]
  }
]


___SANDBOXED_JS_FOR_SERVER___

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


___SERVER_PERMISSIONS___

[
  {
    "instance": {
      "key": {
        "publicId": "read_request",
        "versionId": "1"
      },
      "param": [
        {
          "key": "remoteAddressAllowed",
          "value": {
            "type": 8,
            "boolean": true
          }
        },
        {
          "key": "headersAllowed",
          "value": {
            "type": 8,
            "boolean": true
          }
        },
        {
          "key": "requestAccess",
          "value": {
            "type": 1,
            "string": "specific"
          }
        },
        {
          "key": "headerAccess",
          "value": {
            "type": 1,
            "string": "any"
          }
        },
        {
          "key": "queryParameterAccess",
          "value": {
            "type": 1,
            "string": "any"
          }
        }
      ]
    },
    "clientAnnotations": {
      "isEditedByUser": true
    },
    "isRequired": true
  },
  {
    "instance": {
      "key": {
        "publicId": "access_template_storage",
        "versionId": "1"
      },
      "param": []
    },
    "isRequired": true
  },
  {
    "instance": {
      "key": {
        "publicId": "read_event_data",
        "versionId": "1"
      },
      "param": [
        {
          "key": "keyPatterns",
          "value": {
            "type": 2,
            "listItem": [
              {
                "type": 1,
                "string": "ip_override"
              }
            ]
          }
        },
        {
          "key": "eventDataAccess",
          "value": {
            "type": 1,
            "string": "specific"
          }
        }
      ]
    },
    "clientAnnotations": {
      "isEditedByUser": true
    },
    "isRequired": true
  },
  {
    "instance": {
      "key": {
        "publicId": "send_http",
        "versionId": "1"
      },
      "param": [
        {
          "key": "allowedUrls",
          "value": {
            "type": 1,
            "string": "specific"
          }
        },
        {
          "key": "urls",
          "value": {
            "type": 2,
            "listItem": [
              {
                "type": 1,
                "string": "https://api.leadfeeder.com/v1/ip/enrich*"
              },
              {
                "type": 1,
                "string": "https://api.lf-discover.com/companies*"
              }
            ]
          }
        }
      ]
    },
    "clientAnnotations": {
      "isEditedByUser": true
    },
    "isRequired": true
  },
  {
    "instance": {
      "key": {
        "publicId": "logging",
        "versionId": "1"
      },
      "param": [
        {
          "key": "environments",
          "value": {
            "type": 1,
            "string": "debug"
          }
        }
      ]
    },
    "clientAnnotations": {
      "isEditedByUser": true
    },
    "isRequired": true
  }
]


___TESTS___

scenarios:
- name: v1 company match with company filter returns object
  code: |-
    mockData.onlyCompanies = true;
    mock('sendHttpRequest', function (url, options) {
      assertThat(url).isEqualTo('https://api.leadfeeder.com/v1/ip/enrich?ip=46.232.186.202&account_id=123456');
      return Promise.create(function (resolve) { resolve({statusCode: 200, headers: {}, body: companyBody}); });
    });
    return runCode(mockData).then(function (result) {
      logToConsole('RESULT', result);
      assertThat(result.company_name).isEqualTo('microsys-sacker IT AG');
      assertThat(result.company_type).isEqualTo('company');
    });
- name: v1 company match with company filter and key company_name
  code: |-
    mockData.onlyCompanies = true;
    mockData.jsonParseKey = true;
    mockData.jsonParseKeyName = 'company_name';
    mock('sendHttpRequest', function () {
      return Promise.create(function (resolve) { resolve({statusCode: 200, headers: {}, body: companyBody}); });
    });
    return runCode(mockData).then(function (result) {
      logToConsole('RESULT', result);
      assertThat(result).isEqualTo('microsys-sacker IT AG');
    });
- name: debug output with company filter shows step ok
  code: |-
    mockData.onlyCompanies = true;
    mockData.debugOutput = true;
    mock('sendHttpRequest', function () {
      return Promise.create(function (resolve) { resolve({statusCode: 200, headers: {}, body: companyBody}); });
    });
    return runCode(mockData).then(function (result) {
      logToConsole('RESULT', result);
      assertThat(result.step).isEqualTo('ok');
      assertThat(result.company_type_seen).isEqualTo('company');
      assertThat(result.result.company_name).isEqualTo('microsys-sacker IT AG');
    });
- name: nested key with simplified output explains mismatch in debug output
  code: |-
    mockData.debugOutput = true;
    mockData.jsonParseKey = true;
    mockData.jsonParseKeyName = 'data.relationships.company.attributes.name';
    mock('sendHttpRequest', function () {
      return Promise.create(function (resolve) { resolve({statusCode: 200, headers: {}, body: companyBody}); });
    });
    return runCode(mockData).then(function (result) {
      logToConsole('RESULT', result);
      assertThat(result.step).isEqualTo('key_not_found');
      assertThat(result.result).isEqualTo('undefined');
    });
- name: v1 shared network with company filter returns undefined
  code: |-
    mockData.onlyCompanies = true;
    mock('sendHttpRequest', function () {
      return Promise.create(function (resolve) { resolve({statusCode: 200, headers: {}, body: sharedBody}); });
    });
    return runCode(mockData).then(function (result) {
      logToConsole('RESULT', result);
      assertThat(result).isUndefined();
    });
setup: |-
  const Promise = require('Promise');
  const JSON = require('JSON');
  const logToConsole = require('logToConsole');
  const mockData = {
    apiType: 'v1',
    apiKey: 'test-key',
    accountId: '123456',
    ip: '46.232.186.202',
    outputFormat: 'simplified',
    timeout: '5000'
  };
  const companyBody = JSON.stringify({
    data: {
      type: 'enriched_ip',
      id: '4623218620',
      attributes: {
        ip_address: '46.232.186.202',
        company_type: 'company',
        confidence_score: 'medium',
        location: {id: 'l', type: 'ip_location', attributes: {city: 'Munich', region: 'Bayern', country_code: 'DE', geonames_id: '1'}}
      },
      relationships: {
        company: {id: '3976807', type: 'company', attributes: {name: 'microsys-sacker IT AG', url: 'https://msitag.ch'}}
      }
    },
    meta: {num_results: 1, request_id: 'test'}
  });
  const sharedBody = JSON.stringify({
    data: {
      type: 'enriched_ip',
      id: '1',
      attributes: {ip_address: '46.232.186.202', company_type: 'shared_network', confidence_score: 'high', location: {attributes: {country_code: 'DE'}}},
      relationships: {network: {id: '46.232.186.202', type: 'network', attributes: {name: 'Example ISP'}}}
    },
    meta: {num_results: 0, request_id: 'test'}
  });


___NOTES___

Created on 26/08/2023, 16:17:12

Leadfeeder API v1 support (see issue #3):
- New default for new variables: GET https://api.leadfeeder.com/v1/ip/enrich
  with required account_id query parameter and X-Api-Key header
- Legacy IP-Enrich API (api.lf-discover.com) kept as option; existing
  variables without the new field stay on legacy (no breaking change)
- Output format for API v1: simplified flat object or raw JSON:API response
- Option to return a value only for company_type = company
- Non-200 responses return undefined and are never cached
- Cache lifetime, request timeout, bypass cache and debug output options
- Template tests

