const encodeUriComponent = require('encodeUriComponent');
const getEventData = require('getEventData');
const getRemoteAddress = require('getRemoteAddress');
const getTimestampMillis = require('getTimestampMillis');
const getType = require('getType');
const JSON = require('JSON');
const makeInteger = require('makeInteger');
const makeString = require('makeString');
const sendHttpRequest = require('sendHttpRequest');
const sha256Sync = require('sha256Sync');
const templateDataStorage = require('templateDataStorage');

/*==============================================================================
==============================================================================*/

// Variables created before the API selector existed have no apiType and keep using the legacy API.
const apiType = data.apiType || 'legacy';
const ip = data.ip || getEventData('ip_override') || getRemoteAddress();
const requestUrl = getRequestUrl(apiType, ip);
const cacheKey = sha256Sync('leadfeeder_' + requestUrl + data.apiKey);

const cachedBody = getCachedBody(cacheKey);
if (cachedBody) return mapResponse(cachedBody);

return sendHttpRequest(requestUrl, getRequestOptions())
  .then((result) => {
    if (result.statusCode !== 200) return;

    const parsedBody = safeJsonParse(result.body);
    if (!parsedBody) return;

    storeInCache(cacheKey, parsedBody);
    return mapResponse(parsedBody);
  })
  .catch(() => undefined);

/*==============================================================================
  Vendor related functions
==============================================================================*/

function getRequestUrl(apiType, ip) {
  if (apiType === 'v1') {
    return (
      'https://api.leadfeeder.com/v1/ip/enrich?ip=' + enc(ip) + '&account_id=' + enc(data.accountId)
    );
  }

  return 'https://api.lf-discover.com/companies?ip=' + enc(ip);
}

function getRequestOptions() {
  return {
    headers: {
      Accept: 'application/json',
      'User-Agent': 'Stape',
      'X-Api-Key': data.apiKey
    },
    method: 'GET',
    timeout: 5000
  };
}

function mapResponse(body) {
  if (apiType === 'v1' && data.onlyCompanies && !isCompanyMatch(body)) return;
  if (!data.jsonParseKey) return body;

  const paths = makeString(data.jsonParseKeyName)
    .split(',')
    .map((path) => path.trim())
    .filter((path) => path);
  if (paths.length === 1) return getValueByPath(body, paths[0]);

  const selectedKeys = pickPaths(body, paths);
  return data.objectOutput === 'flat' ? flattenObject(selectedKeys) : selectedKeys;
}

// Leadfeeder counts a lookup as a match only when company_type is 'company'. Shared networks (ISPs,
// mobile carriers) also return 200, with company_type 'shared_network'.
function isCompanyMatch(body) {
  const attributes = body.data && body.data.attributes;
  return !!attributes && attributes.company_type === 'company';
}

/*==============================================================================
  Helpers
==============================================================================*/

function getCachedBody(cacheKey) {
  if (!data.storeResponse) return;

  const cacheTimestampKey = cacheKey + '_timestamp';
  const cachedBody = templateDataStorage.getItemCopy(cacheKey);
  const cachedTimestamp = templateDataStorage.getItemCopy(cacheTimestampKey);
  const expirationTimeMillis = makeInteger(data.expirationTime) * 60 * 60 * 1000;

  if (
    expirationTimeMillis > 0 &&
    cachedTimestamp &&
    getTimestampMillis() - makeInteger(cachedTimestamp) >= expirationTimeMillis
  ) {
    templateDataStorage.removeItem(cacheKey);
    templateDataStorage.removeItem(cacheTimestampKey);
    return;
  }

  return cachedBody;
}

function storeInCache(cacheKey, body) {
  if (!data.storeResponse) return;
  templateDataStorage.setItemCopy(cacheKey, body);
  templateDataStorage.setItemCopy(cacheKey + '_timestamp', getTimestampMillis());
}

function getValueByPath(obj, path) {
  return makeString(path)
    .split('.')
    .reduce((value, key) => {
      if (['object', 'array'].indexOf(getType(value)) === -1) return undefined;
      return value[key];
    }, obj);
}

// Keeps only the given paths, with their nesting. Paths that don't exist are left out.
function pickPaths(source, paths) {
  const result = {};
  paths.forEach((path) => {
    const value = getValueByPath(source, path);
    if (value === undefined) return;

    const keys = path.split('.');
    let pointer = result;
    keys.forEach((key, index) => {
      if (index === keys.length - 1) {
        pointer[key] = value;
        return;
      }
      if (getType(pointer[key]) !== 'object') pointer[key] = {};
      pointer = pointer[key];
    });
  });
  return result;
}

function flattenObject(obj) {
  const result = {};
  for (let key in obj) {
    if (!obj.hasOwnProperty(key)) continue;

    if (['object', 'array'].indexOf(getType(obj[key])) !== -1) {
      const flatChild = flattenObject(obj[key]);
      for (let childKey in flatChild) {
        if (!flatChild.hasOwnProperty(childKey)) continue;
        result[key + '_' + childKey] = flatChild[childKey];
      }
    } else {
      result[key] = obj[key];
    }
  }
  return result;
}

// JSON.parse throws on a non-JSON body (e.g. an HTML error page), and a throw inside .then() is not
// caught by .catch() in sandboxed JS: the variable would silently resolve to undefined.
function safeJsonParse(body) {
  if (getType(body) !== 'string') return;
  const trimmedBody = body.trim();
  const firstChar = trimmedBody.charAt(0);
  const lastChar = trimmedBody.charAt(trimmedBody.length - 1);
  const looksLikeJson =
    (firstChar === '{' && lastChar === '}') || (firstChar === '[' && lastChar === ']');
  if (!looksLikeJson) return;
  return JSON.parse(trimmedBody);
}

function enc(data) {
  if (['null', 'undefined'].indexOf(getType(data)) !== -1) data = '';
  return encodeUriComponent(makeString(data));
}
