# Maharashtra police-station data and intelligence layer

## Data sources and boundaries

HER-NET uses OpenStreetMap's `amenity=police` objects as a **discovery layer**. The importer runs this Maharashtra state-area Overpass query:

```overpass
[out:json][timeout:180];
area["name"="Maharashtra"]["admin_level"="4"]->.a;
nwr["amenity"="police"](area.a);
out center tags;
```

The source can contain nodes, ways and relations; records may be unnamed, duplicated in the real-world sense, incomplete, outdated or incorrectly tagged. The importer preserves the OSM object type/ID, coordinates, tags and source URL, and upserts into `public.police_station_candidates` using `(osm_type, osm_id)`. This is an object-level dedupe key, not a guarantee that each row is a distinct staffed station.

**Attribution:** display `© OpenStreetMap contributors` and retain links to individual OSM objects. OSM data is available under the Open Database License (ODbL); review the ODbL attribution/share-alike obligations before redistributing a derived database.

## Never auto-promote OSM data

- All imported rows start with `review_status = 'pending'`.
- Candidates are stored in a separate table from `public.police_stations`.
- OSM candidates are not eligible for station assignment, official station membership, responder routing or station-arrival/geofence detection.
- A HER-NET super-admin must cross-check the station name and coordinates against an authoritative Maharashtra Police / government record, then add a separate pending record to `police_stations` with that official source reference.
- Only the existing verification-and-activation process makes a station eligible for operational HER-NET features.
- Do not interpret `is_active` as a real-time police-duty status. It only means the verified station record is enabled in HER-NET.

## Intelligence currently shown

1. The mobile Police Stations page maps the user's current location, verified stations and OSM discovery candidates with distinct markers.
2. It sorts both lists by GPS distance when the user explicitly taps Find nearby stations.
3. The super-admin directory displays active verified-station counts, OSM candidate counts, tagged-district coverage, source links and live HER-NET assigned/acknowledged incident workload per station.
4. The app explicitly labels OSM points as unverified, and the dashboard describes operational police availability as unavailable.

This is a proximity and HER-NET incident-workload layer. It is **not** police CAD, an officer GPS feed, duty-roster data, a live station-open/closed feed, a dispatch acknowledgement integration or a response-time prediction system. No such external operational feed is connected.

## Count sanity checks — not import targets

Official and reported totals vary by date and scope:
- The Ministry of Home Affairs / PIB reported 1,204 Maharashtra police stations covered by CCTNS as of 1 February 2026 (published 11 March 2026): https://www.pib.gov.in/PressReleasePage.aspx?PRID=2238241
- A Nagpur Today report on 22 July 2026 described a 17 July 2026 RTI reply showing 1,292 sanctioned Maharashtra police stations, including commissionerates, district police and railway police: https://www.nagpurtoday.in/rti-reveals-maharashtra-has-1292-police-stations-nagpur-region-accounts-for-89/
- A Maharashtra OSM extract catalogue reported 302 mapped `amenity=police` points in its September 2026 layer inventory: https://geo2day.com/asia/india/maharashtra.html

These numbers are not interchangeable: they have different dates, definitions and completeness. The OSM count is not expected to match the official station total. The OSM import is a base layer only; missing facilities must be verified and added from official records.

## Refresh and review

Run **Sync Maharashtra from OSM** from the protected super-admin Police Stations page. The Edge Function requires a valid signed-in JWT and active super-admin membership, calls Overpass, and inserts/updates only the candidate table. A failed Overpass request leaves existing candidate rows untouched. Review candidates periodically, check each source URL and authoritative record, then enter verified records into the separate official directory.
