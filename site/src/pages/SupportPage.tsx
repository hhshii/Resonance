import { MailIcon } from "lucide-react";
import { Link } from "react-router-dom";
import type { Locale } from "@/components/Layout";
import {
  Accordion,
  AccordionItem,
  AccordionPanel,
  AccordionTrigger,
} from "@/components/ui/accordion";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardDescription,
  CardFrame,
  CardFrameDescription,
  CardFrameHeader,
  CardFrameTitle,
  CardHeader,
  CardPanel,
  CardTitle,
} from "@/components/ui/card";

export function SupportPage({ locale }: { locale: Locale }) {
  const isZh = locale === "zh";

  const faqs = isZh
    ? [
        {
          id: "no-data",
          q: "为什么打开后显示没有记录？",
          a: "请依次检查：1) 打开 Apple「健康」App → 浏览 → 听觉 →「耳机音频音量」，确认系统中已有历史样本；2) 前往「设置 → 健康 → 数据访问与设备 → 耳机回声」开启读取权限；3) 若在 iPad 上使用，请确认「设置 → Apple 账户 → iCloud」中已开启「健康」同步。",
        },
        {
          id: "network",
          q: "为什么系统可能会弹出无线数据权限提示？",
          a: "耳机回声完全离线运行、不含任何网络请求代码。在中国大陆 iOS 设备上系统可能按默认策略弹出无线数据提示，你可以放心选择拒绝，所有功能均不受任何影响。",
        },
        {
          id: "methodology",
          q: "时长与等效声级是如何计算的？",
          a: "本应用统计的是 Apple 健康记录到的「有音频播放的时长」（而非单纯佩戴时长）。同一时间的重叠样本已自动去重；间隔不超过 180 秒的相邻片段合并为一次收听；等效声级采用按秒加权的声能公式 10 × log10(Σ(t × 10^(dB/10)) / Σt) 计算。",
        },
        {
          id: "devices",
          q: "为什么有时会出现「未知耳机」或同名耳机合并？",
          a: "耳机名称和型号完全取决于系统写入 Apple 健康时的设备元数据。若某副蓝牙耳机未提供型号标识，应用会归类为「未知耳机」（不会把 iPhone 或 Apple Watch 误算成耳机）；两副同名同款耳机因元数据一致可能会合并统计。",
        },
      ]
    : [
        {
          id: "no-data",
          q: "Why do I see no listening records?",
          a: "Please verify: (1) Apple Health → Browse → Hearing → Headphone Audio Levels contains recorded samples; (2) Settings → Health → Data Access & Devices → Resonance has read permission enabled; (3) On iPad, iCloud Health sync is turned on.",
        },
        {
          id: "network",
          q: "Does Resonance connect to the internet or upload my data?",
          a: "Never. Resonance runs 100% locally with zero network frameworks, zero analytics, and zero cloud servers. Even if you deny wireless data access, every feature works identically.",
        },
        {
          id: "methodology",
          q: "How are listening duration and sound levels calculated?",
          a: "Resonance analyzes recorded audio playback samples from Apple Health. Overlapping intervals are deduplicated so time is never double-counted, gaps up to 180 seconds belong to the same session, and average sound levels use time-weighted equivalent energy (10 × log10(Σ(t × 10^(dB/10)) / Σt)).",
        },
        {
          id: "devices",
          q: "Why do I see 'Unknown Headphones' or merged devices?",
          a: "Headphone grouping relies solely on device metadata written to Apple Health. If an accessory omits identifiers, it appears as Unknown Headphones rather than attributing playback to your iPhone or Apple Watch.",
        },
      ];

  return (
    <div className="mx-auto max-w-3xl space-y-6">
      <div className="space-y-2">
        <Badge variant="secondary">{isZh ? "支持与帮助" : "Support & Help"}</Badge>
        <h1 className="font-heading text-2xl font-semibold tracking-tight sm:text-3xl">
          {isZh ? "常见问题与技术支持" : "Frequently Asked Questions"}
        </h1>
        <p className="text-sm leading-relaxed text-muted-foreground">
          {isZh
            ? "关于 Apple 健康授权、统计口径与多设备使用的解答。"
            : "Answers about Apple Health permissions, methodology, and device support."}
        </p>
      </div>

      <CardFrame>
        <CardFrameHeader>
          <CardFrameTitle>{isZh ? "常见问题" : "FAQ"}</CardFrameTitle>
          <CardFrameDescription>
            {isZh ? "点击展开查看详细说明" : "Select a question to expand"}
          </CardFrameDescription>
        </CardFrameHeader>
        <Card>
          <CardPanel className="py-2">
            <Accordion defaultValue={["no-data"]}>
              {faqs.map((item) => (
                <AccordionItem key={item.id} value={item.id}>
                  <AccordionTrigger>{item.q}</AccordionTrigger>
                  <AccordionPanel>{item.a}</AccordionPanel>
                </AccordionItem>
              ))}
            </Accordion>
          </CardPanel>
        </Card>
      </CardFrame>

      <Card className="motion-card">
        <CardHeader>
          <CardTitle>{isZh ? "联系开发者" : "Contact Developer"}</CardTitle>
          <CardDescription>
            {isZh
              ? "如遇问题、耳机型号识别反馈或功能建议，欢迎随时发邮件联系。"
              : "Found a bug, unrecognized headphone model, or have a suggestion? Send an email anytime."}
          </CardDescription>
        </CardHeader>
        <CardPanel className="flex flex-col items-stretch gap-2.5 sm:flex-row sm:items-center">
          <Button
            className="motion-press w-full sm:w-auto"
            render={<a href="mailto:sngfw123@gmail.com" />}
          >
            <MailIcon className="size-4" />
            sngfw123@gmail.com
          </Button>
          <Button
            variant="outline"
            className="motion-press w-full sm:w-auto"
            render={<Link to="/privacy" />}
          >
            {isZh ? "查看隐私政策" : "Privacy Policy"}
          </Button>
        </CardPanel>
      </Card>
    </div>
  );
}
