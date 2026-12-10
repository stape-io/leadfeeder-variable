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
  "description": "Leadfeeder IP-Enrich API allows you to uncover company information related to an IPv4 or IPv6 address.",
  "containerContexts": [
    "SERVER"
  ]
}


___TEMPLATE_PARAMETERS___

[
  {
    "type": "SELECT",
    "name": "apiType",
    "displayName": "API",
    "macrosInSelect": false,
    "selectItems": [
      {
        "value": "v1",
        "displayValue": "Leadfeeder API v1 (recommended)"
      },
      {
        "value": "legacy",
        "displayValue": "IP-Enrich API (legacy - existing API keys only)"
      }
    ],
    "notSetText": "Select an API",
    "simpleValueType": true,
    "valueValidators": [
      {
        "type": "NON_EMPTY"
      }
    ],
    "help": "Select \u003cb\u003eLeadfeeder API v1\u003c/b\u003e for new setups. Leadfeeder no longer issues API keys for the legacy IP-Enrich API (\u003ci\u003eapi.lf-discover.com\u003c/i\u003e). Variables created before this option existed keep using the legacy API until an API is selected and saved."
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
    "help": "Create it in Leadfeeder under \u003ci\u003eSettings → Personal → API Keys\u003c/i\u003e. Requires an active IP Enrich subscription."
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
    "help": "The Leadfeeder account ID. It is returned by \u003ci\u003eGET https://api.leadfeeder.com/v1/accounts\u003c/i\u003e."
  },
  {
    "type": "TEXT",
    "name": "ip",
    "displayName": "IP Address",
    "simpleValueType": true,
    "help": "Optional. If not set, the \u003ci\u003eip_override\u003c/i\u003e Event Data parameter is used, then the IP address of the incoming request."
  },
  {
    "type": "CHECKBOX",
    "name": "onlyCompanies",
    "checkboxText": "Return data only for company matches",
    "simpleValueType": true,
    "enablingConditions": [
      {
        "paramName": "apiType",
        "paramValue": "v1",
        "type": "EQUALS"
      }
    ],
    "help": "Returns \u003ci\u003eundefined\u003c/i\u003e when the IP address belongs to a shared network, such as an ISP or a mobile carrier (\u003ci\u003ecompany_type\u003c/i\u003e other than \u003ci\u003ecompany\u003c/i\u003e)."
  },
  {
    "type": "CHECKBOX",
    "name": "jsonParseKey",
    "checkboxText": "Extract keys from data",
    "simpleValueType": true,
    "subParams": [
      {
        "type": "TEXT",
        "name": "jsonParseKeyName",
        "displayName": "Key Names",
        "simpleValueType": true,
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
        "help": "Dot-separated path to a key. API v1 example: \u003ci\u003edata.relationships.company.attributes.name\u003c/i\u003e. Legacy API example: \u003ci\u003ecompany.domain\u003c/i\u003e.\u003cbr/\u003e\u003cbr/\u003eOne path returns its value. Several comma-separated paths return an object with only those keys, for example \u003ci\u003edata.attributes.company_type, data.relationships.company.attributes.name\u003c/i\u003e. Paths that don't exist are left out.",
        "valueHint": "data.relationships.company.attributes.name"
      },
      {
        "type": "RADIO",
        "name": "objectOutput",
        "displayName": "Output object structure (several keys)",
        "radioItems": [
          {
            "value": "nested",
            "displayValue": "Nested object, with the same structure as the API response"
          },
          {
            "value": "flat",
            "displayValue": "Flat object, with the path's keys joined by an underscore (e.g. data_attributes_company_type)"
          }
        ],
        "simpleValueType": true,
        "defaultValue": "nested",
        "enablingConditions": [
          {
            "paramName": "jsonParseKey",
            "paramValue": true,
            "type": "EQUALS"
          }
        ]
      }
    ]
  },
  {
    "type": "CHECKBOX",
    "name": "storeResponse",
    "checkboxText": "Store response in cache",
    "simpleValueType": true,
    "help": "Store successful responses in Template Storage. Requests for the same IP address are answered from the cache until it expires. Error responses are never cached.",
    "subParams": [
      {
        "type": "TEXT",
        "name": "expirationTime",
        "displayName": "Cache Expiration Time (Hours)",
        "simpleValueType": true,
        "defaultValue": 24,
        "valueValidators": [
          {
            "type": "POSITIVE_NUMBER"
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
  }
]


___SANDBOXED_JS_FOR_SERVER___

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
  }
]


___TESTS___

scenarios:
- name: '[API v1] Sends the request with account_id and returns the parsed response'
  code: |-
    mock('sendHttpRequest', (url, options) => {
      assertThat(url).isEqualTo(
        'https://api.leadfeeder.com/v1/ip/enrich?ip=46.232.186.202&account_id=123456'
      );
      assertThat(options.method).isEqualTo('GET');
      assertThat(options.timeout).isEqualTo(5000);
      assertThat(options.headers['X-Api-Key']).isEqualTo('test-key');
      return respond(200, companyBody);
    });

    runCode(mockData).then((result) => {
      assertApi('sendHttpRequest').wasCalled();
      assertThat(result).isEqualTo(JSON.parse(companyBody));
    });
- name: '[Legacy API] Uses the legacy endpoint when the API field is not set'
  code: |-
    const legacyBody = JSON.stringify({
      id: '1',
      company: { name: 'Leadfeeder', domain: 'leadfeeder.com' }
    });
    mock('sendHttpRequest', (url, options) => {
      assertThat(url).isEqualTo('https://api.lf-discover.com/companies?ip=46.232.186.202');
      assertThat(options.headers['X-Api-Key']).isEqualTo('test-key');
      return respond(200, legacyBody);
    });

    runCode({
      apiKey: 'test-key',
      accountId: '123456',
      ip: '46.232.186.202',
      onlyCompanies: true,
      jsonParseKey: true,
      jsonParseKeyName: 'company.domain'
    }).then((result) => {
      assertThat(result).isEqualTo('leadfeeder.com');
    });
- name: '[IP] Falls back to ip_override, then to the remote address'
  code: |-
    const requestedUrls = [];
    mock('sendHttpRequest', (url) => {
      requestedUrls.push(url);
      return respond(200, companyBody);
    });
    mock('getEventData', (key) => (key === 'ip_override' ? '1.1.1.1' : undefined));
    mock('getRemoteAddress', '2.2.2.2');
    mockData.ip = undefined;

    runCode(mockData).then(() => {
      mock('getEventData', undefined);
      return runCode(mockData).then(() => {
        assertThat(requestedUrls[0]).contains('ip=1.1.1.1&');
        assertThat(requestedUrls[1]).contains('ip=2.2.2.2&');
      });
    });
- name: '[Company filter] Returns undefined for a shared network, the response for a company'
  code: |-
    const sharedNetworkBody = JSON.stringify({
      data: {
        type: 'enriched_ip',
        attributes: { ip_address: '46.232.186.202', company_type: 'shared_network' },
        relationships: { network: { id: '46.232.186.202', attributes: { name: 'Example ISP' } } }
      }
    });
    let responseBody = sharedNetworkBody;
    mock('sendHttpRequest', () => respond(200, responseBody));
    mockData.onlyCompanies = true;

    runCode(mockData).then((sharedNetworkResult) => {
      assertThat(sharedNetworkResult).isUndefined();
      responseBody = companyBody;
      return runCode(mockData).then((companyResult) => {
        assertThat(companyResult).isEqualTo(JSON.parse(companyBody));
      });
    });
- name: '[Key extraction] Returns the value at the path, undefined when the path does not exist'
  code: |-
    mock('sendHttpRequest', () => respond(200, companyBody));
    mockData.jsonParseKey = true;
    mockData.jsonParseKeyName = 'data.relationships.company.attributes.name';

    runCode(mockData).then((nameResult) => {
      assertThat(nameResult).isEqualTo('microsys-sacker IT AG');
      mockData.jsonParseKeyName = 'data.relationships.company.attributes.name.missing.path';
      return runCode(mockData).then((missingResult) => {
        assertThat(missingResult).isUndefined();
      });
    });
- name: '[Key extraction] Returns only the listed keys, as a nested or flat object'
  code: |-
    mock('sendHttpRequest', () => respond(200, companyBody));
    mockData.jsonParseKey = true;
    mockData.jsonParseKeyName =
      'data.attributes.company_type, data.relationships.company.attributes.name, data.missing';

    runCode(mockData).then((nestedResult) => {
      assertThat(nestedResult).isEqualTo({
        data: {
          attributes: { company_type: 'company' },
          relationships: { company: { attributes: { name: 'microsys-sacker IT AG' } } }
        }
      });
      mockData.objectOutput = 'flat';
      return runCode(mockData).then((flatResult) => {
        assertThat(flatResult).isEqualTo({
          data_attributes_company_type: 'company',
          data_relationships_company_attributes_name: 'microsys-sacker IT AG'
        });
      });
    });
- name: '[Failure] Returns undefined and caches nothing for errors, non-JSON bodies and rejections'
  code: |-
    let cacheWrites = 0;
    mockObject('templateDataStorage', {
      getItemCopy: () => undefined,
      setItemCopy: () => {
        cacheWrites++;
      },
      removeItem: () => {}
    });
    mockData.storeResponse = true;
    mockData.expirationTime = '24';

    const responses = [
      () => respond(404, '{"message":"The company information tied to this IP address was not found."}'),
      () => respond(429, '{"errors":[{"code":"rate_limit_exceeded","title":"Too many requests"}]}'),
      () => respond(502, '<html><body>Bad Gateway</body></html>'),
      () => respond(200, '<html><body>Maintenance</body></html>'),
      () => Promise.create((resolve, reject) => reject({ reason: 'timed_out' }))
    ];
    let requestIndex = 0;
    mock('sendHttpRequest', () => responses[requestIndex++]());

    const runNext = () => {
      if (requestIndex === responses.length) return;
      return runCode(mockData).then((result) => {
        assertThat(result).isUndefined();
        return runNext();
      });
    };
    runNext().then(() => {
      assertThat(requestIndex).isEqualTo(responses.length);
      assertThat(cacheWrites).isEqualTo(0);
    });
- name: '[Cache] Serves a stored response without a new request until it expires'
  code: |-
    const storage = {};
    mockObject('templateDataStorage', {
      getItemCopy: (key) => storage[key],
      setItemCopy: (key, value) => {
        storage[key] = value;
      },
      removeItem: (key) => {
        storage[key] = undefined;
      }
    });
    let now = 1000000;
    mock('getTimestampMillis', () => now);
    let requestCount = 0;
    mock('sendHttpRequest', () => {
      requestCount++;
      return respond(200, companyBody);
    });
    mockData.storeResponse = true;
    mockData.expirationTime = '1';
    mockData.jsonParseKey = true;
    mockData.jsonParseKeyName = 'data.relationships.company.id';

    runCode(mockData).then((firstResult) => {
      assertThat(firstResult).isEqualTo('3976807');
      assertThat(requestCount).isEqualTo(1);

      now = now + 30 * 60 * 1000;
      assertThat(runCode(mockData)).isEqualTo('3976807');
      assertThat(requestCount).isEqualTo(1);

      now = now + 60 * 60 * 1000;
      const expiredRun = runCode(mockData);
      assertThat(requestCount).isEqualTo(2);
      return expiredRun.then((expiredResult) => {
        assertThat(expiredResult).isEqualTo('3976807');
      });
    });
setup: |-
  const JSON = require('JSON');
  const Promise = require('Promise');

  const mockData = {
    apiType: 'v1',
    apiKey: 'test-key',
    accountId: '123456',
    ip: '46.232.186.202'
  };

  const companyBody = JSON.stringify({
    data: {
      type: 'enriched_ip',
      id: '4623218620',
      attributes: { ip_address: '46.232.186.202', company_type: 'company' },
      relationships: {
        company: { id: '3976807', type: 'company', attributes: { name: 'microsys-sacker IT AG' } }
      }
    },
    meta: { num_results: 1 }
  });

  const respond = (statusCode, body) =>
    Promise.create((resolve) => resolve({ statusCode: statusCode, headers: {}, body: body }));


___NOTES___

2026-12-10 - Change Notes:
  - Add Leadfeeder API v1 support (api.leadfeeder.com, with the new required Account ID), since Leadfeeder no longer issues keys for the legacy IP-Enrich API; the API choice is required and has no default, so existing variables keep using the legacy API until edited and are not shown as API v1 in the UI
  - Add an option to return data only when the IP address belongs to a company, not a shared network, and let Extract keys from data take several comma-separated paths, returned as a nested or flat object
  - Return undefined and skip caching for non-200 responses, non-JSON bodies and failed requests, instead of caching error bodies; redirects are no longer followed
  - Add a cache expiration time (hours) to the response cache
  - Lower the request timeout from 10 to 5 seconds and add unit tests

Created on 26/08/2023, 16:17:12


