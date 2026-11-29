export type AdminRole = "super_admin" | "police_admin" | "police_officer";

export type Incident = {
  id: string;
  user_id: string;
  status: "active" | "responder_assigned" | "resolved" | "cancelled";
  trigger_type: string;
  latitude: number;
  longitude: number;
  accuracy_m: number | null;
  started_at: string;
  ended_at: string | null;
  reporter_name: string | null;
  reporter_email: string | null;
  reporter_phone: string | null;
  initial_latitude: number | null;
  initial_longitude: number | null;
  initial_accuracy_m: number | null;
  initial_location_captured_at: string | null;
  initial_location_source: string | null;
  profileName: string;
  assignment?: {
    id: string;
    station_id: string;
    station_name: string;
    status: "assigned" | "acknowledged" | "resolved" | "cancelled";
    assigned_at: string;
  };
  offers: number;
  respondersAccepted: number;
};

export type PoliceStation = {
  id: string;
  name: string;
  city: string | null;
  region: string | null;
  latitude: number;
  longitude: number;
};
