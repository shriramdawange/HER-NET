'use client';

import { useEffect } from "react";
import { CircleMarker, MapContainer, Popup, TileLayer, ZoomControl, useMap } from "react-leaflet";
import type { Incident, PoliceStation } from "./types";

type Props = {
  incidents: Incident[];
  stations: PoliceStation[];
  selectedId: string | null;
  onSelect: (id: string) => void;
};

function incidentPoint(incident: Incident): [number, number] {
  const isClosed = incident.status === "resolved" || incident.status === "cancelled";
  if (isClosed && incident.initial_latitude != null && incident.initial_longitude != null) {
    return [incident.initial_latitude, incident.initial_longitude];
  }
  return [incident.latitude, incident.longitude];
}

function FitView({ incidents, selectedId }: { incidents: Incident[]; selectedId: string | null }) {
  const map = useMap();
  useEffect(() => {
    const selected = incidents.find((incident) => incident.id === selectedId);
    if (selected) {
      // Centre the selected marker tightly enough for operators to identify
      // the exact incident block rather than only the city-level area.
      map.setView(incidentPoint(selected), Math.max(map.getZoom(), 15), { animate: true });
      return;
    }
    if (incidents.length === 1) {
      map.setView(incidentPoint(incidents[0]), 12, { animate: true });
      return;
    }
    if (incidents.length > 1) {
      map.fitBounds(incidents.map(incidentPoint), { padding: [35,35], maxZoom: 13 });
    }
  }, [incidents, selectedId, map]);
  return null;
}

export default function IncidentMap({ incidents, stations, selectedId, onSelect }: Props) {
  const center: [number,number] = incidents.length
    ? incidentPoint(incidents[0])
    : [19.8762, 75.3433];

  return (
    <MapContainer center={center} zoom={incidents.length ? 12 : 11} scrollWheelZoom zoomControl={false}>
      <ZoomControl position="bottomright" />
      <FitView incidents={incidents} selectedId={selectedId} />
      <TileLayer
        attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
        url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png"
      />
      {stations.map((station) => (
        <CircleMarker
          key={station.id}
          center={[station.latitude, station.longitude]}
          radius={5}
          pathOptions={{ color: "#5b4778", fillColor: "#8a75aa", fillOpacity: .9, weight: 2 }}
        >
          <Popup>
            <strong>{station.name}</strong><br />
            {[station.city,station.region].filter(Boolean).join(", ")}<br />
            Police station directory point
          </Popup>
        </CircleMarker>
      ))}
      {incidents.map((incident) => {
        const active = incident.status === "active";
        const selected = incident.id === selectedId;
        const color = active ? "#d44d61" : "#c58b3b";
        return (
          <CircleMarker
            key={incident.id}
            center={incidentPoint(incident)}
            radius={selected ? 11 : 8}
            pathOptions={{ color, fillColor: color, fillOpacity: .82, weight: selected ? 4 : 2 }}
            eventHandlers={{ click: () => onSelect(incident.id) }}
          >
            <Popup>
              <strong>{incident.id.slice(0,8).toUpperCase()}</strong><br />
              {incident.status.replaceAll("_"," ")}<br />
              {incident.profileName}
            </Popup>
          </CircleMarker>
        );
      })}
    </MapContainer>
  );
}
