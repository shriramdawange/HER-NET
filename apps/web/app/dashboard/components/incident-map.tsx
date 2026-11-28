'use client';

import { CircleMarker, MapContainer, Popup, TileLayer, ZoomControl } from "react-leaflet";
import type { Incident } from "./types";

type Props = { incidents: Incident[]; selectedId: string | null; onSelect: (id: string) => void };

export default function IncidentMap({ incidents, selectedId, onSelect }: Props) {
  const center: [number,number] = incidents.length
    ? [incidents[0].latitude, incidents[0].longitude]
    : [19.8762, 75.3433];

  return (
    <MapContainer center={center} zoom={incidents.length ? 12 : 11} scrollWheelZoom zoomControl={false}>
      <ZoomControl position="bottomright" />
      <TileLayer
        attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
        url="https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png"
      />
      {incidents.map((incident) => {
        const active = incident.status === "active";
        const selected = incident.id === selectedId;
        const color = active ? "#d44d61" : incident.status === "responder_assigned" ? "#c58b3b" : "#35866f";
        return (
          <CircleMarker
            key={incident.id}
            center={[incident.latitude, incident.longitude]}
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
