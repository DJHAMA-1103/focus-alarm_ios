"use client";

import { useRef, useCallback, useState } from "react";
import { toPng } from "html-to-image";

function FeatureGraphic() {
  return (
    <div
      className="relative overflow-hidden flex items-center justify-between"
      style={{ width: 1024, height: 500 }}
    >
      {/* Background gradient */}
      <div className="absolute inset-0">
        <svg width="1024" height="500" viewBox="0 0 1024 500">
          <defs>
            <linearGradient id="fg-bg" x1="0" y1="0" x2="1" y2="1">
              <stop offset="0%" stopColor="#FF6B35" />
              <stop offset="100%" stopColor="#E8453C" />
            </linearGradient>
          </defs>
          <rect width="1024" height="500" fill="url(#fg-bg)" />
        </svg>
      </div>

      {/* Subtle pattern overlay */}
      <div className="absolute inset-0 opacity-10">
        <div className="absolute top-[-40px] right-[-40px] w-[300px] h-[300px] border-[3px] border-white rounded-full" />
        <div className="absolute bottom-[-60px] left-[-60px] w-[200px] h-[200px] border-[3px] border-white rounded-full" />
      </div>

      {/* Left side: text */}
      <div className="relative z-10 flex flex-col gap-4 pl-16" style={{ maxWidth: 560 }}>
        <h1 className="text-white font-black leading-tight" style={{ fontSize: 52 }}>
          절대 늦잠 자지 않는<br />알람
        </h1>
        <p className="text-white/80 font-medium" style={{ fontSize: 22 }}>
          장소로 이동해야 꺼지는 스마트 기상 알람
        </p>
      </div>

      {/* Right side: app icon + phone hint */}
      <div className="relative z-10 flex items-center gap-6 pr-16">
        {/* Mini app icon */}
        <div
          className="relative overflow-hidden shadow-2xl"
          style={{ width: 160, height: 160, borderRadius: 36 }}
        >
          <svg width="160" height="160" viewBox="0 0 160 160">
            <defs>
              <linearGradient id="icon-bg" x1="0" y1="0" x2="1" y2="1">
                <stop offset="0%" stopColor="#FF6B35" />
                <stop offset="100%" stopColor="#E8453C" />
              </linearGradient>
            </defs>
            <rect width="160" height="160" fill="url(#icon-bg)" />
          </svg>
          <div className="absolute inset-0 flex items-center justify-center" style={{ padding: 18 }}>
            <svg width="100%" height="100%" viewBox="26 26 56 56" fill="none">
              <path d="M30,42L30,30L42,30" stroke="white" strokeWidth="3.5" fill="none" strokeLinecap="round" strokeLinejoin="round" />
              <path d="M66,30L78,30L78,42" stroke="white" strokeWidth="3.5" fill="none" strokeLinecap="round" strokeLinejoin="round" />
              <path d="M30,66L30,78L42,78" stroke="white" strokeWidth="3.5" fill="none" strokeLinecap="round" strokeLinejoin="round" />
              <path d="M78,66L78,78L66,78" stroke="white" strokeWidth="3.5" fill="none" strokeLinecap="round" strokeLinejoin="round" />
              <circle cx="54" cy="54" r="18" stroke="white" strokeWidth="3.5" fill="none" />
              <line x1="54" y1="54" x2="54" y2="43" stroke="white" strokeWidth="3.5" strokeLinecap="round" />
              <line x1="54" y1="54" x2="62" y2="48" stroke="white" strokeWidth="3.5" strokeLinecap="round" />
              <circle cx="54" cy="54" r="2.5" fill="white" />
            </svg>
          </div>
          {/* White border to pop from gradient bg */}
          <div className="absolute inset-0 rounded-[36px] border-[3px] border-white/30" />
        </div>
      </div>
    </div>
  );
}

export default function FeaturePage() {
  const ref = useRef<HTMLDivElement>(null);
  const [exporting, setExporting] = useState(false);

  const exportImage = useCallback(async () => {
    if (!ref.current) return;
    setExporting(true);
    await toPng(ref.current, { width: 1024, height: 500, pixelRatio: 1, cacheBust: true });
    const dataUrl = await toPng(ref.current, { width: 1024, height: 500, pixelRatio: 1, cacheBust: true });
    const link = document.createElement("a");
    link.download = "feature-graphic-1024x500.png";
    link.href = dataUrl;
    link.click();
    setExporting(false);
  }, []);

  return (
    <div className="min-h-screen bg-gray-900 flex flex-col items-center justify-center gap-8 p-8">
      <h1 className="text-white text-2xl font-bold">Play Store 피처 그래픽 (1024×500)</h1>

      <div className="bg-gray-800 p-4 rounded-2xl">
        <div ref={ref}>
          <FeatureGraphic />
        </div>
      </div>

      <div className="flex flex-col items-center gap-2">
        <button
          onClick={exportImage}
          disabled={exporting}
          className="bg-white text-gray-900 px-8 py-3 rounded-lg font-semibold hover:bg-gray-100 disabled:opacity-50"
        >
          {exporting ? "내보내는 중..." : "PNG 다운로드 (1024×500)"}
        </button>
        <p className="text-gray-400 text-sm">Google Play Console → 스토어 등록정보 → 그래픽 이미지</p>
      </div>
    </div>
  );
}
