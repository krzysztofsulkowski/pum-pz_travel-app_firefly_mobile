# Country boundary display data

`countries.geojson.gz` is a display-only derivative of the backend's Natural Earth
**v5.1.2**, Admin 0 Countries, **1:10 million**, WGS84 dataset. Natural Earth data
is [public domain](https://www.naturalearthdata.com/about/terms-of-use/).
The app retains the visible Natural Earth credit and source link.

Upstream: https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/ne_10m_admin_0_countries.geojson

The input is `Firefly.Api/Data/countries.geojson.gz` from backend commit `71dcd22`:
SHA256 `9eb0d84cd13c11c2d8bd933491641e9e20e5746b71799aeaf584da5a53cb791f`.
That backend pins upstream SHA256
`239eec57ac17f100a11e2536cffc56752c318b50ae765b0918ff7aab4ce8f255`.

Run `scripts/build-country-boundaries.py` with Python 3 and Shapely 2.1.2 to
reproduce the asset from that local input; no network download is performed.
Shapely is build tooling only (BSD-3-Clause), not an app dependency. Its GEOS
library is LGPL-2.1-or-later; neither library is distributed with the app.

The script repairs invalid polygon geometry with buffer(0), as the backend does,
then simplifies with a 0.01 degree tolerance and per-feature topology preservation.
Coordinates are rounded to six decimal places, falling back to unrounded values
if rounding invalidates a feature. Only geometry, unique IDs and backend ISO codes
remain; the asset has deterministic gzip compression. All **251 source features**
and **239 distinct codes** are retained, including multiple parts for the same code.
Compressed size: **1,612,351 bytes** (backend input: 4,439,192); decoded: 4,345,255.
Output SHA256 `3eeba77a902391afdd29c2e0601a6078a72eb441601cb7769c162c160cefd02b`.

ISO_A2_EH and backend overrides are preserved exactly: Somaliland -> SO;
Northern Cyprus, Cyprus No Mans Area, Akrotiri and Dhekelia -> CY;
Guantanamo -> CU. No new sovereignty or proximity rules are applied.

These are generalized cartographic, mostly de facto boundaries. Simplification
is for display and may create small seams between independently simplified
features or differences from the map's basemap at high zoom. It must never be
used for country detection. Visited/transit flags come exclusively from the API;
the app does not infer a country from stops, routes or flights.
