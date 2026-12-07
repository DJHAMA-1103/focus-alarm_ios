"use client";

import { useRef, useCallback, useState, useEffect } from "react";
import { toPng } from "html-to-image";

/* ─── Mock App Screens (rendered as React components) ─── */

function MockStatusBar() {
  return (
    <div className="flex items-center justify-between h-[40px] pl-5 pr-5 pt-[3px] text-[12px] text-[#1A1A1A]">
      <span className="font-semibold w-[60px] text-center">9:41</span>
      <div className="flex items-center gap-1">
        <svg width="16" height="12" viewBox="0 0 16 12" fill="none">
          <rect x="0" y="5" width="3" height="7" rx="0.5" fill="#1A1A1A" />
          <rect x="4" y="3" width="3" height="9" rx="0.5" fill="#1A1A1A" />
          <rect x="8" y="1" width="3" height="11" rx="0.5" fill="#1A1A1A" />
          <rect x="12" y="0" width="3" height="12" rx="0.5" fill="#1A1A1A" opacity="0.3" />
        </svg>
        <svg width="16" height="12" viewBox="0 0 16 12" fill="none">
          <path d="M8 2C5.5 2 3.2 3 1.5 4.7L0 3.2C2.1 1.2 4.9 0 8 0s5.9 1.2 8 3.2l-1.5 1.5C12.8 3 10.5 2 8 2z" fill="#1A1A1A" opacity="0.3" />
          <path d="M8 5C6.3 5 4.8 5.7 3.7 6.8L2.2 5.3C3.7 3.8 5.7 3 8 3s4.3.8 5.8 2.3L12.3 6.8C11.2 5.7 9.7 5 8 5z" fill="#1A1A1A" opacity="0.5" />
          <path d="M8 8c-1 0-1.9.4-2.6 1.1L4 7.7C5 6.7 6.4 6 8 6s3 .7 4 1.7l-1.4 1.4C9.9 8.4 9 8 8 8z" fill="#1A1A1A" />
          <circle cx="8" cy="11" r="1.5" fill="#1A1A1A" />
        </svg>
        <svg width="24" height="12" viewBox="0 0 24 12" fill="none">
          <rect x="0" y="1" width="20" height="10" rx="2" stroke="#1A1A1A" strokeWidth="1" fill="none" />
          <rect x="1.5" y="2.5" width="14" height="7" rx="1" fill="#1A1A1A" />
          <rect x="21" y="4" width="2" height="4" rx="0.5" fill="#1A1A1A" opacity="0.4" />
        </svg>
      </div>
    </div>
  );
}

function MockNavBar() {
  return (
    <div className="flex justify-center pb-2 pt-1">
      <div className="w-[134px] h-[5px] bg-[#1A1A1A] rounded-full opacity-20" />
    </div>
  );
}

/* ─── Screen 1: Main (Alarm List) ─── */
function ScreenMain() {
  return (
    <div className="flex flex-col h-full bg-white">
      <MockStatusBar />
      <div className="flex-1 flex flex-col px-5">
        <div className="h-2" />
        <div className="grid grid-cols-[40px_1fr_40px] items-center">
          <div />
          <div className="justify-self-center bg-[#1A1A1A] text-white px-5 py-2 rounded-[20px] text-[13px] font-medium">알람</div>
          <div className="w-10 h-10 flex items-center justify-center">
            <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="#6C757D" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round">
              <path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z" />
              <circle cx="12" cy="12" r="3" />
            </svg>
          </div>
        </div>
        <div className="h-6" />

        {/* Alarm items */}
        <div className="flex flex-col gap-3 flex-1">
          <AlarmItem time="06:30" period="AM" label="기상 알람" days="매일" enabled={true} hasPhoto={true} />
          <AlarmItem time="07:00" period="AM" label="운동 알람" days="월 수 금" enabled={true} hasPhoto={true} />
          <AlarmItem time="08:00" period="AM" label="출근 알람" days="평일" enabled={false} hasPhoto={false} />
        </div>

        <div className="py-4">
          <button className="w-full h-[52px] bg-[#1A1A1A] text-white rounded-[26px] text-[15px] font-semibold flex items-center justify-center gap-2">
            추가
          </button>
        </div>
      </div>
      <MockNavBar />
    </div>
  );
}

function AlarmItem({ time, period, label, days, enabled, hasPhoto }: {
  time: string; period: string; label: string; days: string; enabled: boolean; hasPhoto: boolean;
}) {
  return (
    <div className="bg-[#F8F9FA] rounded-[16px] p-4 flex items-center justify-between">
      <div className="flex flex-col gap-0.5">
        <span className="text-[11px] text-[#6C757D] font-medium">{label}</span>
        <span className={`text-[26px] font-light tracking-wider ${enabled ? "text-[#1A1A1A]" : "text-[#CED4DA]"}`}>
          {time} <span className="text-[14px]">{period}</span>
        </span>
        <span className="text-[12px] text-[#6C757D]">{days}</span>
        {!hasPhoto && <span className="text-[11px] text-[#805112] mt-0.5">⚠ 사진 미등록</span>}
      </div>
      <div className={`w-[46px] h-[28px] rounded-full flex items-center ${enabled ? "bg-[#1A1A1A] justify-end px-[3px]" : "bg-[#E9ECEF] justify-start px-[6px]"}`}>
        <div className={enabled ? "w-[22px] h-[22px] rounded-full bg-white" : "w-[14px] h-[14px] rounded-full bg-[#6C757D]"} />
      </div>
    </div>
  );
}

/* ─── Screen 2: Camera Matching (Dismiss) ─── */
function ScreenCameraMatch() {
  return (
    <div className="flex flex-col h-full bg-[#1A1A1A] relative overflow-hidden">
      {/* Fake camera background */}
      <div className="absolute inset-0 bg-gradient-to-br from-[#2a2a2a] to-[#111]" />
      {/* Simulated room photo overlay */}
      <div className="absolute inset-0 opacity-20">
        <div className="w-full h-full bg-gradient-to-b from-[#8B7355]/40 via-[#A0926B]/30 to-[#6B5B45]/40" />
      </div>

      {/* Instruction */}
      <div className="relative z-10 flex justify-center pt-14">
        <div className="bg-black/60 rounded-[16px] px-5 py-3">
          <p className="text-white text-[15px] font-medium text-center">
            사진과 같은 위치에서<br />카메라를 맞춰주세요
          </p>
        </div>
      </div>

      {/* Viewfinder overlay */}
      <div className="relative z-10 flex-1 flex items-center justify-center">
        <div className="w-[200px] h-[200px] relative">
          <div className="absolute top-0 left-0 w-10 h-10 border-t-[3px] border-l-[3px] border-white/70 rounded-tl-md" />
          <div className="absolute top-0 right-0 w-10 h-10 border-t-[3px] border-r-[3px] border-white/70 rounded-tr-md" />
          <div className="absolute bottom-0 left-0 w-10 h-10 border-b-[3px] border-l-[3px] border-white/70 rounded-bl-md" />
          <div className="absolute bottom-0 right-0 w-10 h-10 border-b-[3px] border-r-[3px] border-white/70 rounded-br-md" />
        </div>
      </div>

      {/* Bottom panel */}
      <div className="relative z-10 bg-black/70 rounded-t-[24px] px-6 py-5">
        <div className="text-center">
          <span className="text-[48px] font-light text-[#28A745]">87%</span>
        </div>
        <div className="w-full h-[6px] bg-white/20 rounded-full mt-2 overflow-hidden">
          <div className="h-full bg-[#28A745] rounded-full" style={{ width: "87%" }} />
        </div>
        <p className="text-white/70 text-[13px] text-center mt-2">1.5초간 유지하세요…</p>
      </div>
    </div>
  );
}

/* ─── Screen 3: Alarm Setting ─── */
function ScreenAlarmSetting() {
  return (
    <div className="flex flex-col h-full bg-white">
      <MockStatusBar />
      <div className="flex-1 flex flex-col px-5 overflow-hidden">
        <div className="h-3" />
        {/* Header */}
        <div className="flex items-center justify-between">
          <div className="w-10 h-10 flex items-center justify-center">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="#1A1A1A" strokeWidth="2" strokeLinecap="round">
              <line x1="18" y1="6" x2="6" y2="18" /><line x1="6" y1="6" x2="18" y2="18" />
            </svg>
          </div>
          <span className="text-[16px] font-semibold text-[#1A1A1A]">새 알람</span>
          <button className="text-[#1A1A1A] text-[15px] font-semibold px-2">저장</button>
        </div>

        <div className="h-6" />

        {/* Time */}
        <div className="bg-[#F8F9FA] rounded-[24px] py-10 flex items-center justify-center">
          <span className="text-[56px] font-light text-[#1A1A1A] tracking-[2px]">06:30</span>
        </div>

        <div className="h-5" />

        {/* Repeat */}
        <span className="text-[14px] font-medium text-[#1A1A1A]">반복</span>
        <div className="h-2" />
        <div className="flex justify-between">
          {["월", "화", "수", "목", "금", "토", "일"].map((day, i) => (
            <div key={day} className={`w-[36px] h-[36px] rounded-full flex items-center justify-center text-[13px] font-medium border
              ${i < 5 ? "bg-[#1A1A1A] text-white border-[#1A1A1A]" : "bg-[#F8F9FA] text-[#6C757D] border-[#E9ECEF]"}`}>
              {day}
            </div>
          ))}
        </div>

        <div className="h-5" />

        {/* Sound */}
        <span className="text-[14px] font-medium text-[#1A1A1A]">알람 소리</span>
        <div className="h-2" />
        <div className="flex gap-2">
          <div className="flex-1 bg-[#F8F9FA] rounded-[16px] border border-[#E9ECEF] px-4 py-3 flex items-center justify-between">
            <span className="text-[14px] text-[#1A1A1A]">기본 알람음</span>
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#6C757D" strokeWidth="2"><path d="M6 9l6 6 6-6" /></svg>
          </div>
          <div className="w-10 h-10 rounded-[12px] bg-[#F8F9FA] border border-[#E9ECEF] flex items-center justify-center">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="#1A1A1A"><path d="M8 5v14l11-7z" /></svg>
          </div>
        </div>

        <div className="h-5" />

        {/* Volume */}
        <span className="text-[14px] font-medium text-[#1A1A1A]">알람 볼륨</span>
        <div className="h-2" />
        <div className="bg-[#F8F9FA] rounded-[16px] px-4 py-3 flex items-center gap-2">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#6C757D" strokeWidth="2"><path d="M11 5L6 9H2v6h4l5 4V5z" /></svg>
          <div className="flex-1 h-[4px] bg-[#E9ECEF] rounded-full relative">
            <div className="h-full bg-[#1A1A1A] rounded-full" style={{ width: "100%" }} />
            <div className="absolute top-1/2 -translate-y-1/2 w-[14px] h-[14px] bg-[#1A1A1A] rounded-full shadow" style={{ left: "calc(100% - 7px)" }} />
          </div>
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#6C757D" strokeWidth="2"><path d="M11 5L6 9H2v6h4l5 4V5z" /><path d="M19.07 4.93a10 10 0 0 1 0 14.14M15.54 8.46a5 5 0 0 1 0 7.07" /></svg>
          <span className="text-[13px] text-[#1A1A1A] w-[36px] text-right">기본</span>
        </div>

        <div className="h-5" />

        {/* Photo */}
        <span className="text-[14px] font-medium text-[#1A1A1A]">장소 (공통)</span>
        <div className="h-2" />
        <div className="bg-[#F8F9FA] rounded-[16px] border border-[#E9ECEF] h-[100px] flex items-center justify-center gap-2">
          <svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="#6C757D" strokeWidth="1.5">
            <path d="M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z" />
            <circle cx="12" cy="13" r="4" />
          </svg>
          <span className="text-[13px] text-[#6C757D]">장소 사진 촬영</span>
        </div>
      </div>
      <MockNavBar />
    </div>
  );
}

/* ─── Screen 4: Premium / Day-specific Photos ─── */
function ScreenPremium() {
  return (
    <div className="flex flex-col h-full bg-white">
      <MockStatusBar />
      <div className="flex-1 flex flex-col px-5">
        <div className="h-3" />
        {/* Header */}
        <div className="flex items-center justify-between">
          <div className="w-10 h-10 flex items-center justify-center">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="#1A1A1A" strokeWidth="2" strokeLinecap="round">
              <line x1="18" y1="6" x2="6" y2="18" /><line x1="6" y1="6" x2="18" y2="18" />
            </svg>
          </div>
          <span className="text-[16px] font-semibold text-[#1A1A1A]">알람 수정</span>
          <button className="text-[#1A1A1A] text-[15px] font-semibold px-2">저장</button>
        </div>

        <div className="h-6" />

        {/* Time */}
        <div className="bg-[#F8F9FA] rounded-[24px] py-8 flex items-center justify-center">
          <span className="text-[52px] font-light text-[#1A1A1A] tracking-[2px]">06:30</span>
        </div>

        <div className="h-5" />

        {/* Repeat */}
        <span className="text-[14px] font-medium text-[#1A1A1A]">반복</span>
        <div className="h-2" />
        <div className="flex justify-between">
          {["월", "화", "수", "목", "금", "토", "일"].map((day) => (
            <div key={day} className="w-[36px] h-[36px] rounded-full flex items-center justify-center text-[13px] font-medium bg-[#1A1A1A] text-white border border-[#1A1A1A]">
              {day}
            </div>
          ))}
        </div>

        <div className="h-5" />

        {/* Default Photo */}
        <span className="text-[14px] font-medium text-[#1A1A1A]">기본 사진</span>
        <div className="h-2" />
        <div className="bg-gradient-to-br from-[#8B7355]/40 to-[#6B5B45]/40 rounded-[16px] border border-[#E9ECEF] h-[80px] flex items-center justify-center relative overflow-hidden">
          <div className="absolute inset-0 bg-[#1A1A1A]/30" />
          <span className="relative text-white text-[13px] font-medium">사진 확인</span>
        </div>

        <div className="h-5" />

        {/* Day-specific Photos */}
        <div className="flex items-center gap-2">
          <span className="text-[14px] font-medium text-[#1A1A1A]">요일별 사진</span>
          <span className="bg-[#1A1A1A] text-white text-[10px] px-2 py-0.5 rounded-full font-medium">PRO</span>
        </div>
        <span className="text-[11px] text-[#6C757D] mt-1">요일을 탭하여 장소 사진 설정</span>
        <div className="h-2" />
        <div className="flex gap-2 overflow-x-auto pb-1">
          {["월", "화", "수", "목", "금", "토", "일"].map((day, i) => (
            <div key={day} className="flex flex-col items-center gap-1 flex-shrink-0">
              <div className={`w-[56px] h-[56px] rounded-[12px] border border-[#E9ECEF] flex items-center justify-center overflow-hidden
                ${i < 3 ? "bg-gradient-to-br from-[#8B7355]/30 to-[#A0926B]/30 relative" : "bg-[#F8F9FA]"}`}>
                {i < 3 ? (
                  <div className="absolute top-0.5 right-0.5 w-[14px] h-[14px] bg-[#28A745] rounded-full flex items-center justify-center">
                    <svg width="8" height="8" viewBox="0 0 24 24" fill="none" stroke="white" strokeWidth="3"><path d="M20 6L9 17l-5-5" /></svg>
                  </div>
                ) : (
                  <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="#6C757D" strokeWidth="1.5">
                    <path d="M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z" />
                    <circle cx="12" cy="13" r="4" />
                  </svg>
                )}
              </div>
              <span className="text-[11px] font-medium text-[#6C757D]">{day}</span>
            </div>
          ))}
        </div>

        <div className="h-5" />

        {/* Label */}
        <span className="text-[14px] font-medium text-[#1A1A1A]">라벨</span>
        <div className="h-2" />
        <div className="bg-[#F8F9FA] rounded-[16px] border border-[#E9ECEF] px-4 py-3">
          <span className="text-[14px] text-[#1A1A1A]">기상 알람</span>
        </div>
      </div>
      <MockNavBar />
    </div>
  );
}

/* ─── Screen 5: Camera Capture ─── */
function ScreenCameraCapture() {
  return (
    <div className="flex flex-col h-full bg-[#1A1A1A] relative">
      <div className="absolute inset-0 bg-gradient-to-br from-[#333] to-[#111]" />

      {/* Top bar */}
      <div className="relative z-10 flex items-center p-4 pt-12">
        <div className="w-10 h-10 bg-black/50 rounded-full flex items-center justify-center">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="white" strokeWidth="2" strokeLinecap="round">
            <line x1="18" y1="6" x2="6" y2="18" /><line x1="6" y1="6" x2="18" y2="18" />
          </svg>
        </div>
      </div>

      {/* Instruction */}
      <div className="relative z-10 flex justify-center mt-2">
        <div className="bg-black/70 rounded-[20px] px-5 py-2.5">
          <p className="text-white text-[14px] font-medium text-center">알람을 해제할 장소를 촬영하세요</p>
        </div>
      </div>

      {/* Viewfinder */}
      <div className="relative z-10 flex-1 flex items-center justify-center">
        <div className="w-[220px] h-[220px] relative">
          <div className="absolute top-0 left-0 w-12 h-12 border-t-[3px] border-l-[3px] border-white/60 rounded-tl-lg" />
          <div className="absolute top-0 right-0 w-12 h-12 border-t-[3px] border-r-[3px] border-white/60 rounded-tr-lg" />
          <div className="absolute bottom-0 left-0 w-12 h-12 border-b-[3px] border-l-[3px] border-white/60 rounded-bl-lg" />
          <div className="absolute bottom-0 right-0 w-12 h-12 border-b-[3px] border-r-[3px] border-white/60 rounded-br-lg" />
        </div>
      </div>

      {/* Capture button */}
      <div className="relative z-10 flex justify-center pb-12">
        <div className="w-[72px] h-[72px] rounded-full bg-white flex items-center justify-center">
          <div className="w-[60px] h-[60px] rounded-full bg-[#1A1A1A]" />
        </div>
      </div>
    </div>
  );
}

/* ─── Screen 6: Settings (Premium section) ─── */
function ScreenSettings() {
  return (
    <div className="flex flex-col h-full bg-white">
      <MockStatusBar />
      <div className="flex-1 flex flex-col px-5">
        <div className="h-3" />
        <div className="flex items-center">
          <div className="w-10 h-10 flex items-center justify-center">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="#1A1A1A" strokeWidth="2" strokeLinecap="round">
              <line x1="18" y1="6" x2="6" y2="18" /><line x1="6" y1="6" x2="18" y2="18" />
            </svg>
          </div>
          <span className="flex-1 text-center text-[16px] font-semibold text-[#1A1A1A]">설정</span>
          <div className="w-10" />
        </div>

        <div className="h-6" />

        {/* Premium section */}
        <span className="text-[14px] font-medium text-[#1A1A1A]">프리미엄</span>
        <div className="h-2" />
        <div className="bg-[#F8F9FA] rounded-[16px] p-4 flex flex-col gap-3">
          <div className="flex flex-col gap-2">
            <div className="flex items-center gap-2">
              <span className="text-[14px]">⭐</span>
              <span className="text-[13px] text-[#1A1A1A]">무제한 알람 등록</span>
            </div>
            <div className="flex items-center gap-2">
              <span className="text-[14px]">⭐</span>
              <span className="text-[13px] text-[#1A1A1A] whitespace-nowrap">요일별 다른 장소 등록 가능</span>
            </div>
            <div className="flex items-center gap-2">
              <span className="text-[14px]">⭐</span>
              <span className="text-[13px] text-[#1A1A1A]">광고 없음</span>
            </div>
          </div>
          <span className="text-[11px] text-[#6C757D] text-center">일회성 결제 (영구 사용)</span>
          <button className="w-full h-[44px] bg-[#1A1A1A] text-white rounded-[12px] text-[14px] font-semibold">
            구매하기 - ₩1,900
          </button>
          <button className="text-[#6C757D] text-[13px]">구매 복원</button>
        </div>

        <div className="h-5" />

        {/* Language section */}
        <span className="text-[14px] font-medium text-[#1A1A1A]">언어</span>
        <div className="h-2" />
        <div className="bg-[#F8F9FA] rounded-[16px] overflow-hidden">
          {[
            { name: "시스템 기본", selected: false },
            { name: "한국어", selected: true },
            { name: "English", selected: false },
            { name: "日本語", selected: false },
          ].map((lang, i, arr) => (
            <div key={lang.name}>
              <div className="flex items-center justify-between px-4 py-3">
                <span className="text-[14px] text-[#1A1A1A]">{lang.name}</span>
                {lang.selected && (
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#1A1A1A" strokeWidth="2.5"><path d="M20 6L9 17l-5-5" /></svg>
                )}
              </div>
              {i < arr.length - 1 && <div className="h-[1px] bg-[#E9ECEF] mx-4" />}
            </div>
          ))}
        </div>

        <div className="h-5" />

        {/* Version */}
        <span className="text-[14px] font-medium text-[#1A1A1A]">정보</span>
        <div className="h-2" />
        <div className="bg-[#F8F9FA] rounded-[16px] px-4 py-3 flex items-center justify-between">
          <span className="text-[14px] text-[#1A1A1A]">버전</span>
          <span className="text-[14px] text-[#6C757D]">1.0.0</span>
        </div>
      </div>
      <MockNavBar />
    </div>
  );
}

/* ─── Slide definitions ─── */
interface SlideConfig {
  id: string;
  title: string;
  subtitle: string;
  screen: React.ReactNode;
  gradient: string;
}

const slides: SlideConfig[] = [
  {
    id: "01-hero",
    title: "늦잠을 막는\n사진 미션 알람",
    subtitle: "장소로 이동해야 꺼지는 스마트 알람",
    screen: <RealScreen name="home" />,
    gradient: "from-[#FF6B35] to-[#E8453C]",
  },
  {
    id: "02-camera-match",
    title: "카메라로 정확히\n맞춰야 해제",
    subtitle: "등록한 장소를 85% 이상 일치시켜야 알람이 꺼져요",
    screen: <RealScreen name="mission" />,
    gradient: "from-[#E8453C] to-[#C0392B]",
  },
  {
    id: "03-capture",
    title: "장소를 촬영하면\n알람 준비 완료",
    subtitle: "매일 가는 세면대, 싱크대 등 원하는 장소를 등록하세요",
    screen: <RealScreen name="capture" />,
    gradient: "from-[#FF6B35] to-[#FF8F5E]",
  },
  {
    id: "04-day-photos",
    title: "요일별 다른 장소\n설정 가능",
    subtitle: "월요일은 싱크대, 화요일은 세면대 — 매일 다르게!",
    screen: <RealScreen name="dayPhotos" />,
    gradient: "from-[#E8453C] to-[#FF6B35]",
  },
  {
    id: "05-setting",
    title: "심플하고 직관적인\n알람 설정",
    subtitle: "시간, 요일, 소리, 볼륨을 간편하게 설정하세요",
    screen: <RealScreen name="editor" />,
    gradient: "from-[#FF8F5E] to-[#FF6B35]",
  },
  {
    id: "06-premium",
    title: "광고 없이\n프리미엄으로",
    subtitle: "일회성 결제로 모든 기능을 영구 사용하세요",
    screen: <RealScreen name="settings" />,
    gradient: "from-[#C0392B] to-[#E8453C]",
  },
];

/* ─── Real app capture (appstore-ko-*.png from the Codemagic ios-simulator build) ─── */
function RealScreen({ name }: { name: string }) {
  // eslint-disable-next-line @next/next/no-img-element
  return <img src={`/screens/${name}.png`} alt="" className="w-full h-full object-cover object-top" />;
}

/* ─── Phone Frame (iPhone; the capture already contains the Dynamic Island) ─── */
const PHONE_W = 260;
const PHONE_H = 546;
const PHONE_SCALE = 3.6;

function PhoneFrame({ children }: { children: React.ReactNode }) {
  return (
    <div className="relative" style={{ width: PHONE_W, height: PHONE_H }}>
      <div className="absolute inset-0 rounded-[44px] bg-[#1A1A1A] shadow-2xl" style={{ padding: 8 }}>
        <div className="w-full h-full rounded-[36px] overflow-hidden bg-white">{children}</div>
      </div>
    </div>
  );
}

/* ─── Slide Component (App Store 6.9" iPhone: 1320 x 2868) ─── */
const SLIDE_W = 1320;
const SLIDE_H = 2868;

function Slide({ config }: { config: SlideConfig }) {
  return (
    <div
      className={`bg-gradient-to-br ${config.gradient} flex flex-col items-center overflow-hidden`}
      style={{ width: SLIDE_W, height: SLIDE_H, padding: "190px 90px 0" }}
    >
      <div className="flex flex-col items-center text-center" style={{ gap: 32 }}>
        <h1 className="text-white font-black leading-tight whitespace-pre-line" style={{ fontSize: 104 }}>
          {config.title}
        </h1>
        <p className="text-white/85 font-medium leading-relaxed" style={{ fontSize: 46, maxWidth: 1100 }}>
          {config.subtitle}
        </p>
      </div>
      {/* The phone takes real layout space, so it can never cover the subtitle. */}
      <div className="flex-shrink-0" style={{ width: PHONE_W * PHONE_SCALE, height: PHONE_H * PHONE_SCALE, marginTop: 110 }}>
        <div style={{ transform: `scale(${PHONE_SCALE})`, transformOrigin: "top left" }}>
          <PhoneFrame>{config.screen}</PhoneFrame>
        </div>
      </div>
    </div>
  );
}

/* ─── Preview Wrapper (auto-scales 1080x1920 to fit container) ─── */
function PreviewWrapper({
  children,
  slideRef,
  onClick,
}: {
  children: React.ReactNode;
  slideRef: (el: HTMLDivElement | null) => void;
  onClick: () => void;
}) {
  const containerRef = useRef<HTMLDivElement>(null);
  const [scale, setScale] = useState(0.3);

  const updateScale = useCallback(() => {
    if (containerRef.current) {
      const w = containerRef.current.offsetWidth;
      setScale(w / SLIDE_W);
    }
  }, []);

  return (
    <div
      ref={(el) => {
        (containerRef as React.MutableRefObject<HTMLDivElement | null>).current = el;
        if (el) {
          const w = el.offsetWidth;
          setScale(w / SLIDE_W);
        }
      }}
      className="rounded-xl overflow-hidden shadow-2xl cursor-pointer hover:ring-2 hover:ring-white/30 transition-all relative"
      style={{ width: "100%", aspectRatio: `${SLIDE_W}/${SLIDE_H}` }}
      onClick={onClick}
      title="클릭하여 개별 내보내기"
    >
      <div
        className="absolute top-0 left-0 origin-top-left"
        style={{ width: SLIDE_W, height: SLIDE_H, transform: `scale(${scale})` }}
      >
        <div ref={slideRef}>{children}</div>
      </div>
    </div>
  );
}

/* ─── Main Page ─── */
export default function Home() {
  // ?only=N renders one slide at full size for headless export.
  const [only, setOnly] = useState<number | null>(null);
  useEffect(() => {
    const value = new URLSearchParams(window.location.search).get("only");
    if (value !== null) setOnly(Number(value));
  }, []);
  const slideRefs = useRef<(HTMLDivElement | null)[]>([]);
  const [exporting, setExporting] = useState(false);
  const [exportStatus, setExportStatus] = useState("");

  const exportSlide = useCallback(async (index: number) => {
    const node = slideRefs.current[index];
    if (!node) return;

    // Double-call trick for font warming
    await toPng(node, {
      width: SLIDE_W,
      height: SLIDE_H,
      pixelRatio: 1,
      cacheBust: true,
    });

    const dataUrl = await toPng(node, {
      width: SLIDE_W,
      height: SLIDE_H,
      pixelRatio: 1,
      cacheBust: true,
    });

    const link = document.createElement("a");
    link.download = `${slides[index].id}-1320x2868.png`;
    link.href = dataUrl;
    link.click();
  }, []);

  const exportAll = useCallback(async () => {
    setExporting(true);
    for (let i = 0; i < slides.length; i++) {
      setExportStatus(`${i + 1}/${slides.length} 내보내는 중...`);
      await exportSlide(i);
      await new Promise((r) => setTimeout(r, 500));
    }
    setExportStatus("완료!");
    setExporting(false);
    setTimeout(() => setExportStatus(""), 2000);
  }, [exportSlide]);

  if (only !== null && slides[only]) {
    return <div style={{ width: SLIDE_W, height: SLIDE_H }}><Slide config={slides[only]} /></div>;
  }

  return (
    <div className="min-h-screen bg-gray-900 py-10">
      {/* Controls */}
      <div className="sticky top-0 z-50 bg-gray-900/95 backdrop-blur border-b border-gray-700 px-6 py-4 mb-8">
        <div className="max-w-7xl mx-auto flex items-center justify-between">
          <div>
            <h1 className="text-white text-xl font-bold">Focus Alarm — App Store Screenshots (iPhone 6.9")</h1>
            <p className="text-gray-400 text-sm">1320 × 2868px · {slides.length}장</p>
          </div>
          <div className="flex items-center gap-4">
            {exportStatus && <span className="text-gray-300 text-sm">{exportStatus}</span>}
            <button
              onClick={exportAll}
              disabled={exporting}
              className="bg-white text-gray-900 px-6 py-2.5 rounded-lg font-semibold text-sm hover:bg-gray-100 disabled:opacity-50 disabled:cursor-not-allowed"
            >
              {exporting ? "내보내는 중..." : "전체 내보내기 (PNG)"}
            </button>
          </div>
        </div>
      </div>

      {/* Preview grid */}
      <div className="max-w-7xl mx-auto px-6">
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-8">
          {slides.map((slide, index) => (
            <div key={slide.id} className="flex flex-col gap-3">
              {/* Scaled preview */}
              <PreviewWrapper
                slideRef={(el) => { slideRefs.current[index] = el; }}
                onClick={() => exportSlide(index)}
              >
                <Slide config={slide} />
              </PreviewWrapper>
              <div className="flex items-center justify-between">
                <span className="text-gray-300 text-sm font-medium">{index + 1}. {slide.title.replace("\n", " ")}</span>
                <button
                  onClick={() => exportSlide(index)}
                  className="text-gray-400 text-xs hover:text-white transition-colors"
                >
                  PNG 내보내기
                </button>
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
