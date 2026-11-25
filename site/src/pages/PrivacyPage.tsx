import type { Locale } from "@/components/Layout";
import { Badge } from "@/components/ui/badge";
import {
  Card,
  CardFrame,
  CardFrameDescription,
  CardFrameHeader,
  CardFrameTitle,
  CardPanel,
} from "@/components/ui/card";
import { Separator } from "@/components/ui/separator";

export function PrivacyPage({ locale }: { locale: Locale }) {
  const isZh = locale === "zh";

  return (
    <div className="mx-auto max-w-3xl space-y-6">
      <div className="space-y-2">
        <Badge variant="info">
          {isZh ? "生效与更新日期：2026-11-25" : "Last Updated: 2026-11-25"}
        </Badge>
        <h1 className="font-heading text-2xl font-semibold tracking-tight sm:text-3xl">
          {isZh ? "隐私政策" : "Privacy Policy"}
        </h1>
        <p className="text-sm leading-relaxed text-muted-foreground">
          {isZh
            ? "耳机回声（Resonance）严格遵循最小权限与 100% 本地离线原则处理您的数据。"
            : "Resonance is designed around minimal permissions and 100% on-device offline processing."}
        </p>
      </div>

      {isZh ? (
        <CardFrame>
          <CardFrameHeader>
            <CardFrameTitle>耳机回声（Resonance）隐私声明</CardFrameTitle>
            <CardFrameDescription>
              只读 Apple HealthKit · 无账号 · 零上传
            </CardFrameDescription>
          </CardFrameHeader>
          <Card>
            <CardPanel className="space-y-5 pt-6 text-sm leading-relaxed">
              <p>
                <strong>耳机回声（Resonance）</strong>
                是一款注重隐私的本地音频聆听统计应用。我们承诺绝不收集、上传、出售或与第三方共享您的任何个人健康信息。
              </p>

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">1. 我们读取哪些数据</h2>
                <ul className="list-disc space-y-1.5 pl-5 text-muted-foreground">
                  <li>
                    仅在获得您的明确授权后，通过 Apple HealthKit{" "}
                    <strong className="text-foreground">只读</strong>
                    访问「耳机音频音量（Headphone Audio Exposure）」记录，以及该记录附带的设备元数据（如耳机名称、型号标识）。
                  </li>
                  <li>
                    本应用<strong className="text-foreground">不会</strong>向 Apple
                    健康写入、修改或删除任何数据。
                  </li>
                </ul>
              </div>

              <Separator />

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">2. 数据如何在本机处理</h2>
                <ul className="list-disc space-y-1.5 pl-5 text-muted-foreground">
                  <li>
                    所有时长汇总、24 小时分布、趋势图表、音量统计和耳机占比均
                    <strong className="text-foreground">
                      完全在您的 iPhone / iPad 本地离线计算
                    </strong>
                    。
                  </li>
                  <li>
                    为加快下次启动速度，应用仅会在本机沙盒中缓存汇总后的统计摘要及界面偏好设置（如语言、时间范围），不建立账号，不连接开发者服务器，不提供云端同步。
                  </li>
                  <li>
                    当您使用「分享图片」功能时，仅在您主动点击系统分享面板后，由 iOS
                    系统将生成的统计海报传递给您选择的目标应用。
                  </li>
                </ul>
              </div>

              <Separator />

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">
                  3. Apple HealthKit 数据保护承诺
                </h2>
                <ul className="list-disc space-y-1.5 pl-5 text-muted-foreground">
                  <li>
                    我们<strong className="text-foreground">绝不</strong>将任何通过
                    HealthKit 获取的数据用于广告、营销、数据挖掘或第三方分析。
                  </li>
                  <li>
                    本应用不包含任何第三方统计 SDK、广告 SDK 或网络追踪组件。
                  </li>
                </ul>
              </div>

              <Separator />

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">
                  4. 您的控制权与数据删除
                </h2>
                <ul className="list-disc space-y-1.5 pl-5 text-muted-foreground">
                  <li>
                    您可随时前往{" "}
                    <strong className="text-foreground">
                      设置 → 健康 → 数据访问与设备 → 耳机回声
                    </strong>{" "}
                    撤销读取权限。
                  </li>
                  <li>
                    卸载本应用后，应用在本机沙盒中保存的全部本地缓存与偏好设置将被系统一并清除。
                  </li>
                </ul>
              </div>

              <Separator />

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">5. 非医疗声明</h2>
                <p className="text-muted-foreground">
                  应用展示的聆听时长、等效声级与 ≥80 dB(A)
                  占比仅用于个人收听习惯参考，不构成任何医疗诊断或听力健康建议。
                </p>
              </div>

              <Separator />

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">6. 联系我们</h2>
                <p className="text-muted-foreground">
                  如对本隐私政策有任何疑问，请通过邮件联系：{" "}
                  <a
                    href="mailto:sngfw123@gmail.com"
                    className="font-medium text-foreground underline underline-offset-4"
                  >
                    sngfw123@gmail.com
                  </a>
                </p>
              </div>
            </CardPanel>
          </Card>
        </CardFrame>
      ) : (
        <CardFrame>
          <CardFrameHeader>
            <CardFrameTitle>Resonance Privacy Statement</CardFrameTitle>
            <CardFrameDescription>
              Read-Only Apple HealthKit · No Accounts · Zero Uploads
            </CardFrameDescription>
          </CardFrameHeader>
          <Card>
            <CardPanel className="space-y-5 pt-6 text-sm leading-relaxed">
              <p>
                <strong>Resonance</strong> is a privacy-first, offline-only listening
                statistics app. We never collect, transmit, sell, or share any of your
                personal or health data.
              </p>

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">1. Data We Access</h2>
                <ul className="list-disc space-y-1.5 pl-5 text-muted-foreground">
                  <li>
                    With your explicit permission, Resonance requests{" "}
                    <strong className="text-foreground">read-only</strong> access to Apple
                    Health's{" "}
                    <strong className="text-foreground">
                      Headphone Audio Exposure
                    </strong>{" "}
                    records and their associated device metadata (such as headphone name
                    and model identifier).
                  </li>
                  <li>
                    Resonance never writes, modifies, or deletes any records in Apple
                    Health.
                  </li>
                </ul>
              </div>

              <Separator />

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">
                  2. On-Device Processing &amp; Storage
                </h2>
                <ul className="list-disc space-y-1.5 pl-5 text-muted-foreground">
                  <li>
                    All listening duration totals, 24-hour profiles, multi-scale trends,
                    sound level statistics, and per-headphone shares are computed{" "}
                    <strong className="text-foreground">
                      100% locally on your iPhone or iPad
                    </strong>
                    .
                  </li>
                  <li>
                    Only computed summary caches and UI preferences are stored inside your
                    device's local app sandbox. There are no user accounts, developer
                    servers, or cloud sync.
                  </li>
                  <li>
                    When you export a share poster, the image is passed to the standard
                    iOS Share Sheet only when you explicitly tap Share.
                  </li>
                </ul>
              </div>

              <Separator />

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">
                  3. Apple HealthKit Commitment
                </h2>
                <ul className="list-disc space-y-1.5 pl-5 text-muted-foreground">
                  <li>
                    We <strong className="text-foreground">never</strong> use HealthKit
                    data for advertising, marketing, data mining, or sharing with third
                    parties.
                  </li>
                  <li>
                    Resonance contains zero third-party analytics SDKs, advertising
                    frameworks, or network trackers.
                  </li>
                </ul>
              </div>

              <Separator />

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">
                  4. Your Control &amp; Deletion
                </h2>
                <ul className="list-disc space-y-1.5 pl-5 text-muted-foreground">
                  <li>
                    Revoke read access anytime in{" "}
                    <strong className="text-foreground">
                      Settings → Health → Data Access &amp; Devices → Resonance
                    </strong>
                    .
                  </li>
                  <li>
                    Deleting the app immediately removes all local caches and preferences
                    stored on your device.
                  </li>
                </ul>
              </div>

              <Separator />

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">
                  5. Informational Reference Only
                </h2>
                <p className="text-muted-foreground">
                  Equivalent sound levels and ≥80 dB(A) duration shares are provided
                  solely for personal listening awareness and do not constitute medical
                  advice or hearing diagnosis.
                </p>
              </div>

              <Separator />

              <div className="space-y-1.5">
                <h2 className="font-semibold text-foreground">6. Contact</h2>
                <p className="text-muted-foreground">
                  Questions about this Privacy Policy? Email{" "}
                  <a
                    href="mailto:sngfw123@gmail.com"
                    className="font-medium text-foreground underline underline-offset-4"
                  >
                    sngfw123@gmail.com
                  </a>
                  .
                </p>
              </div>
            </CardPanel>
          </Card>
        </CardFrame>
      )}
    </div>
  );
}
