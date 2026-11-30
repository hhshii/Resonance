export const APP_STORE_URL = "https://apps.apple.com/app/id6839256369";
export const CONTACT_EMAIL = "sngfw123@gmail.com";

export interface GearProfile {
  id: string;
  name: string;
  modelCode: string;
  image: string;
  totalHoursZh: string;
  totalHoursEn: string;
  sharePercent: number;
  leqDb: number;
  safePercent: number;
  peakHour: number;
  spanDays: number;
  hourlyMinutes: number[];
}

export const GEAR_PROFILES: GearProfile[] = [
  {
    id: "airpods-max",
    name: "AirPods Max (USB-C)",
    modelCode: "A3184",
    image: "/media/gear-max.png",
    totalHoursZh: "572 小时 29 分",
    totalHoursEn: "572h 29m",
    sharePercent: 66.5,
    leqDb: 74,
    safePercent: 96,
    peakHour: 8,
    spanDays: 757,
    hourlyMinutes: [
      18, 6, 0, 0, 0, 12, 46, 184, 345, 290, 240, 210, 142, 168, 224, 246, 198,
      152, 118, 144, 186, 204, 152, 74,
    ],
  },
  {
    id: "airpods-pro-2",
    name: "AirPods Pro 2",
    modelCode: "A3048",
    image: "/media/gear-pro2.png",
    totalHoursZh: "184 小时 12 分",
    totalHoursEn: "184h 12m",
    sharePercent: 21.4,
    leqDb: 76,
    safePercent: 92,
    peakHour: 18,
    spanDays: 512,
    hourlyMinutes: [
      8, 0, 0, 0, 0, 0, 24, 112, 196, 108, 72, 64, 98, 122, 86, 94, 146, 214,
      286, 192, 118, 84, 46, 22,
    ],
  },
  {
    id: "sony-wh",
    name: "Sony WH-1000XM5",
    modelCode: "YY2954",
    image: "/media/gear-sony.png",
    totalHoursZh: "68 小时 45 分",
    totalHoursEn: "68h 45m",
    sharePercent: 8.0,
    leqDb: 72,
    safePercent: 98,
    peakHour: 22,
    spanDays: 294,
    hourlyMinutes: [
      42, 16, 4, 0, 0, 0, 0, 14, 28, 44, 52, 36, 22, 48, 84, 96, 78, 62, 74,
      118, 164, 218, 264, 158,
    ],
  },
  {
    id: "freeclip",
    name: "HUAWEI FreeClip",
    modelCode: "T0017C",
    image: "/media/gear-freeclip.png",
    totalHoursZh: "35 小时 38 分",
    totalHoursEn: "35h 38m",
    sharePercent: 4.1,
    leqDb: 71,
    safePercent: 99,
    peakHour: 14,
    spanDays: 148,
    hourlyMinutes: [
      0, 0, 0, 0, 0, 0, 18, 42, 66, 94, 128, 144, 112, 154, 182, 164, 138, 92,
      54, 38, 26, 14, 6, 0,
    ],
  },
];

export function formatHourRange(hour: number): string {
  const start = String(hour).padStart(2, "0");
  const end = String((hour + 1) % 24).padStart(2, "0");
  return `${start}:00–${end}:00`;
}
