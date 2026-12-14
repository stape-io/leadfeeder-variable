# Leadfeeder IP-Enrich Variable for Google Tag Manager Server Side

The Leadfeeder IP-Enrich variable looks up an IPv4 or IPv6 address in the Leadfeeder IP Enrich API and returns the company data linked to it.

## How it works

1. **IP address**: The variable uses the **IP Address** field. If it is empty, it uses the `ip_override` Event Data parameter, then the IP address of the incoming request.
2. **Cache check**: If **Store response in cache** is enabled, the variable returns the cached response for the IP address while it hasn't expired, without calling the API.
3. **API request**: The variable sends a GET request to the selected API:
   - _Leadfeeder API v1 (recommended)_: `https://api.leadfeeder.com/v1/ip/enrich?ip=<ip>&account_id=<account id>`
   - _IP-Enrich API (legacy)_: `https://api.lf-discover.com/companies?ip=<ip>`
4. **Output**: The variable returns the API response, or only the keys listed in **Extract keys from data**. It returns `undefined` when the API doesn't answer with HTTP 200 and a JSON body; these responses are never cached.

## Parameters

- **API** (required): The Leadfeeder API to call. The two APIs return different response formats, so **Key Names** paths differ between them.
  - _Leadfeeder API v1 (recommended)_: Select it for all new setups.
  - _IP-Enrich API (legacy - existing API keys only)_: Leadfeeder no longer issues keys for it.

  Variables created before this option existed keep using the legacy API. They show no API selected, and one must be selected before they can be saved again.
- **API Key**: Your Leadfeeder API key, from _Settings → Personal → API Keys_ in Leadfeeder. It requires an active IP Enrich subscription. [Learn more](https://docs.leadfeeder.com/api/public/authentication-354547m0).
- **Account ID** (API v1 only): Your Leadfeeder account ID. Find it with `GET https://api.leadfeeder.com/v1/accounts`.
- **IP Address** (optional): The IP address to look up.
- **Return data only for company matches** (API v1 only): Returns `undefined` when the IP address belongs to a shared network, such as an ISP or a mobile carrier. Leadfeeder only counts a lookup as a match when `company_type` is `company`.
- **Extract keys from data**: Returns only some keys instead of the whole response.
  - **Key Names**: One or more dot-separated paths, separated by commas, for example `data.relationships.company.attributes.name` for API v1, or `company.domain` for the legacy API. One path returns its value. Several paths return an object with only those keys. Paths that don't exist are left out.
  - **Output object structure** (several keys only):
    - _Nested object_: Keeps the structure of the API response, for example `{"data": {"attributes": {"company_type": "company"}}}`.
    - _Flat object_: Joins each path's keys with an underscore, for example `{"data_attributes_company_type": "company"}`.
- **Store response in cache**: Stores successful responses in Template Storage, so repeated lookups of the same IP address don't call the API.
  - **Cache Expiration Time (Hours)**: How long a cached response is used before the API is called again.

## Returned data

With **Leadfeeder API v1**, the variable returns the API response. A shortened example:

```json
{
  "data": {
    "type": "enriched_ip",
    "id": "4623218620",
    "attributes": {
      "ip_address": "46.232.186.202",
      "company_type": "company",
      "confidence_score": "medium",
      "location": {
        "attributes": { "city": "Munich", "region": "Bayern", "country_code": "DE" }
      }
    },
    "relationships": {
      "company": {
        "id": "3976807",
        "type": "company",
        "attributes": {
          "name": "Example Company AG",
          "url": "https://example.com",
          "employee_range": "11-100",
          "address": { "city": "Munich", "country_code": "DE" }
        }
      }
    }
  },
  "meta": { "num_results": 1, "request_id": "a1b2c3d4-0000-0000-0000-000000000000" }
}
```

For a shared network, `company_type` is `shared_network` and `data.relationships` holds `network` instead of `company`. See the full schema in the [Leadfeeder API documentation](https://docs.leadfeeder.com/api/public/enrich-company-ip-address-4008960e0).

With the **Legacy IP-Enrich API**, the variable returns the legacy response, with the company data under `company` (for example `company.name` and `company.domain`). See the [legacy API documentation](https://docs.leadfeeder.com/connectors/ip-enrich-api).

## Useful links

- https://stape.io/blog/leadfeeder-ip-enrich-variable-for-server-google-tag-manager

## Open Source

Leadfeeder IP-Enrich Variable for GTM Server Side is developed and maintained by [Stape Team](https://stape.io/) under the Apache 2.0 license.

### GTM Gallery Status
🟢 [Listed](https://tagmanager.google.com/gallery/#/owners/stape-io/templates/leadfeeder-variable)
