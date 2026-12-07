"use client";

import { useRef, useCallback, useState } from "react";
import { toPng } from "html-to-image";

function AppIcon() {
  return (
    <div
      className="relative overflow-hidden"
      style={{
        width: 512,
        height: 512,
        borderRadius: 108, // Android adaptive icon radius (~21%)
      }}
    >
      {/* Background: orange-to-red diagonal gradient */}
      <div className="absolute inset-0">
        <svg width="512" height="512" viewBox="0 0 512 512">
          <defs>
            <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
              <stop offset="0%" stopColor="#FF6B35" />
              <stop offset="100%" stopColor="#E8453C" />
            </linearGradient>
          </defs>
          <rect width="512" height="512" fill="url(#bg)" />
        </svg>
      </div>

      {/* Foreground: focus frame + clock — viewBox cropped to content area with padding */}
      <div className="absolute inset-0 flex items-center justify-center" style={{ padding: 56 }}>
        <svg width="100%" height="100%" viewBox="26 26 56 56" fill="none">
          {/* Focus frame corners */}
          <path d="M30,42L30,30L42,30" stroke="white" strokeWidth="3.5" fill="none" strokeLinecap="round" strokeLinejoin="round" />
          <path d="M66,30L78,30L78,42" stroke="white" strokeWidth="3.5" fill="none" strokeLinecap="round" strokeLinejoin="round" />
          <path d="M30,66L30,78L42,78" stroke="white" strokeWidth="3.5" fill="none" strokeLinecap="round" strokeLinejoin="round" />
          <path d="M78,66L78,78L66,78" stroke="white" strokeWidth="3.5" fill="none" strokeLinecap="round" strokeLinejoin="round" />

          {/* Clock circle */}
          <circle cx="54" cy="54" r="18" stroke="white" strokeWidth="3.5" fill="none" />

          {/* Hour hand (12 o'clock) */}
          <line x1="54" y1="54" x2="54" y2="43" stroke="white" strokeWidth="3.5" strokeLinecap="round" />

          {/* Minute hand (2 o'clock) */}
          <line x1="54" y1="54" x2="62" y2="48" stroke="white" strokeWidth="3.5" strokeLinecap="round" />

          {/* Center dot */}
          <circle cx="54" cy="54" r="2.5" fill="white" />
        </svg>
      </div>
    </div>
  );
}

export default function IconPage() {
  const iconRef = useRef<HTMLDivElement>(null);
  const [exporting, setExporting] = useState(false);

  const exportIcon = useCallback(async () => {
    if (!iconRef.current) return;
    setExporting(true);

    // Double-call for font/render warming
    await toPng(iconRef.current, { width: 512, height: 512, pixelRatio: 1, cacheBust: true });
    const dataUrl = await toPng(iconRef.current, { width: 512, height: 512, pixelRatio: 1, cacheBust: true });

    const link = document.createElement("a");
    link.download = "app-icon-512x512.png";
    link.href = dataUrl;
    link.click();
    setExporting(false);
  }, []);

  return (
    <div className="min-h-screen bg-gray-900 flex flex-col items-center justify-center gap-8 p-8">
      <h1 className="text-white text-2xl font-bold">Play Store 앱 아이콘 (512×512)</h1>

      <div className="bg-gray-800 p-8 rounded-2xl">
        <div ref={iconRef}>
          <AppIcon />
        </div>
      </div>

      <div className="flex flex-col items-center gap-2">
        <button
          onClick={exportIcon}
          disabled={exporting}
          className="bg-white text-gray-900 px-8 py-3 rounded-lg font-semibold hover:bg-gray-100 disabled:opacity-50"
        >
          {exporting ? "내보내는 중..." : "PNG 다운로드 (512×512)"}
        </button>
        <p className="text-gray-400 text-sm">Google Play Console → 스토어 등록정보 → 앱 아이콘</p>
      </div>
    </div>
  );
}
