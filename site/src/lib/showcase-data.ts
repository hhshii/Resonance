export const APP_STORE_URL = "https://apps.apple.com/app/id6839256369";
export const CONTACT_EMAIL = "sngfw123@gmail.com";

export interface GearProfile {
  id: string;
  name: string;
  image: string;
  totalMinutes: number;
  sharePercent: number;
  leqDb: number;
  spanDays: number;
  hourlyMinutes: number[];
}

export const GEAR_PROFILES: GearProfile[] = [
  {
    id: "airpods-max",
    name: "AirPods Max (USB-C)",
    image: "/media/gear-max.png",
    totalMinutes: 572 * 60 + 29,
    sharePercent: 66.5,
    leqDb: 74,
    spanDays: 757,
    hourlyMinutes: [
      18, 6, 0, 0, 0, 12, 46, 184, 345, 290, 240, 210, 142, 168, 224, 246, 198,
      152, 118, 144, 186, 204, 152, 74,
    ],
  },
  {
    id: "airpods-pro-2",
    name: "AirPods Pro 2",
    image: "/media/gear-pro2.png",
    totalMinutes: 184 * 60 + 12,
    sharePercent: 21.4,
    leqDb: 76,
    spanDays: 512,
    hourlyMinutes: [
      8, 0, 0, 0, 0, 0, 24, 112, 196, 108, 72, 64, 98, 122, 86, 94, 146, 214,
      286, 192, 118, 84, 46, 22,
    ],
  },
  {
    id: "sony-wh",
    name: "Sony WH-1000XM5",
    image: "/media/gear-sony.png",
    totalMinutes: 68 * 60 + 45,
    sharePercent: 8.0,
    leqDb: 72,
    spanDays: 294,
    hourlyMinutes: [
      42, 16, 4, 0, 0, 0, 0, 14, 28, 44, 52, 36, 22, 48, 84, 96, 78, 62, 74,
      118, 164, 218, 264, 158,
    ],
  },
  {
    id: "freeclip",
    name: "HUAWEI FreeClip",
    image: "/media/gear-freeclip.png",
    totalMinutes: 35 * 60 + 38,
    sharePercent: 4.1,
    leqDb: 71,
    spanDays: 148,
    hourlyMinutes: [
      0, 0, 0, 0, 0, 0, 18, 42, 66, 94, 128, 144, 112, 154, 182, 164, 138, 92,
      54, 38, 26, 14, 6, 0,
    ],
  },
];

// Pre-aggregated demo playback. Weekdays run Monday–Sunday; the volume share is duration-weighted.
export const ALL_HISTORY_DEMO = {
  days: 759,
  recordedDays: 562,
  weekdayMinutes: [6430, 7800, 6460, 8400, 7010, 8090, 7474],
  deviceMinutes: GEAR_PROFILES.map((gear) => gear.totalMinutes),
  below80Fraction: 0.95,
};

export function formatHourRange(hour: number): string {
  const start = String(hour).padStart(2, "0");
  const end = String((hour + 1) % 24).padStart(2, "0");
  return `${start}:00–${end}:00`;
}
