import React, { useState } from 'react';

export type UnitControlKey = 'lock' | 'seat' | 'starter' | 'fuel' | 'power';

interface VehiclePhonePreviewProps {
  activeHighlight?: UnitControlKey | null;
  onControlTriggered?: (key: UnitControlKey) => void;
}

export const VehiclePhonePreview: React.FC<VehiclePhonePreviewProps> = ({
  activeHighlight,
  onControlTriggered,
}) => {
  const [isLocked, setIsLocked] = useState(true);
  const [isSeatActive, setIsSeatActive] = useState(false);
  const [isStarterActive, setIsStarterActive] = useState(false);
  const [isFuelActive, setIsFuelActive] = useState(false);
  const [isPowerOn, setIsPowerOn] = useState(false);
  const [activeNav, setActiveNav] = useState<number>(0);
  const [statusMessage, setStatusMessage] = useState(
    'Updated from vehicle on 9/20/2021 01:59 PM'
  );
  const [toastMessage, setToastMessage] = useState<string | null>(null);
  const [imageFailed, setImageFailed] = useState(false);

  const triggerToast = (msg: string) => {
    setStatusMessage(msg);
    setToastMessage(msg);
    window.setTimeout(() => {
      setToastMessage((prev) => (prev === msg ? null : prev));
    }, 2200);
  };

  const handleControlClick = (key: UnitControlKey) => {
    onControlTriggered?.(key);
    switch (key) {
      case 'lock': {
        const next = !isLocked;
        setIsLocked(next);
        triggerToast(next ? 'Vehicle locked' : 'Vehicle unlocked');
        break;
      }
      case 'seat': {
        const next = !isSeatActive;
        setIsSeatActive(next);
        triggerToast(
          next ? 'Seat climate & position activated' : 'Seat control turned off'
        );
        break;
      }
      case 'starter': {
        const next = !isStarterActive;
        setIsStarterActive(next);
        triggerToast(next ? 'Remote starter engaged' : 'Remote starter stopped');
        break;
      }
      case 'fuel': {
        const next = !isFuelActive;
        setIsFuelActive(next);
        triggerToast('Energy & fuel reserve: 100% (556 km)');
        break;
      }
      case 'power': {
        const next = !isPowerOn;
        setIsPowerOn(next);
        triggerToast(
          next ? 'Vehicle unit powered ON' : 'Vehicle unit powered OFF'
        );
        break;
      }
    }
  };

  return (
    <div className="relative mx-auto w-full max-w-[378px] select-none">
      {/* Crisp white device shell matching the reference frame */}
      <div className="rounded-[44px] bg-[#F3F4F6] p-[10px] shadow-[0_28px_70px_-15px_rgba(0,0,0,0.75)] ring-1 ring-white/20">
        {/* Inner screen */}
        <div className="relative flex h-[760px] flex-col overflow-hidden rounded-[35px] bg-[#161719] text-white">
          {/* Status bar + Top App Bar */}
          <div className="relative z-20 bg-[#3A3C3E] border-b border-[#2B2D2F]">
            {/* iOS style status bar */}
            <div className="flex items-center justify-between px-6 pt-3 pb-2 text-[12px] font-semibold tracking-tight text-white tabular-nums">
              <div className="flex items-center gap-1">
                <span>8:09</span>
                <svg className="h-2.5 w-2.5 fill-white" viewBox="0 0 12 12" aria-hidden="true">
                  <path d="M11 1L1 5.5l4.2 1.3L6.5 11 11 1z" />
                </svg>
              </div>
              <div className="flex items-center gap-1.5">
                {/* Signal bars */}
                <svg className="h-3 w-4 fill-white" viewBox="0 0 16 12" aria-hidden="true">
                  <rect x="1" y="8" width="2.2" height="3" rx="0.5" />
                  <rect x="4.5" y="6" width="2.2" height="5" rx="0.5" />
                  <rect x="8" y="3.5" width="2.2" height="7.5" rx="0.5" />
                  <rect x="11.5" y="1" width="2.2" height="10" rx="0.5" opacity="0.35" />
                </svg>
                {/* Wi-Fi */}
                <svg className="h-3 w-3.5 stroke-white fill-none" viewBox="0 0 16 12" strokeWidth="1.6" aria-hidden="true">
                  <path d="M1.5 4.2a9.5 9.5 0 0 1 13 0" strokeLinecap="round" />
                  <path d="M4.2 7a5.8 5.8 0 0 1 7.6 0" strokeLinecap="round" />
                  <circle cx="8" cy="10" r="1" className="fill-white stroke-none" />
                </svg>
                {/* Battery */}
                <div className="flex items-center gap-0.5">
                  <div className="flex h-[10px] w-[19px] items-center rounded-[2.5px] border border-white/60 p-[1.5px]">
                    <div className="h-full w-full rounded-[1px] bg-white" />
                  </div>
                  <div className="h-[4px] w-[1.5px] rounded-r-full bg-white/60" />
                </div>
              </div>
            </div>

            {/* App Header: Bell | iX xDrive50 | Garage Car Icon */}
            <div className="flex h-[46px] items-center justify-between px-4">
              <button
                type="button"
                onClick={() => triggerToast('No new vehicle notifications')}
                aria-label="Vehicle notifications"
                className="flex h-11 w-11 items-center justify-center rounded-md text-white/95 transition-colors hover:bg-white/10 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/40"
              >
                <svg className="h-[21px] w-[21px]" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round">
                  <path d="M18 8a6 6 0 0 0-12 0c0 7-3 9-3 9h18s-3-2-3-9" />
                  <path d="M13.73 21a2 2 0 0 1-3.46 0" />
                </svg>
              </button>

              <span className="text-[15.5px] font-bold tracking-[-0.015em] text-white">
                iX xDrive50
              </span>

              <button
                type="button"
                onClick={() => triggerToast('Garage: BMW iX xDrive50')}
                aria-label="Select vehicle"
                className="flex h-11 w-11 items-center justify-center rounded-md text-white/95 transition-colors hover:bg-white/10 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/40"
              >
                <svg className="h-[22px] w-[24px]" viewBox="0 0 26 20" fill="none" stroke="currentColor" strokeWidth="1.35" strokeLinecap="round" strokeLinejoin="round">
                  <path d="M2 13.5L3.5 9.2L8.2 5.2H17.8L22.5 9.5L24.5 10.5V14H2Z" />
                  <circle cx="6.8" cy="14.5" r="2.1" fill="#3A3C3E" />
                  <circle cx="19.8" cy="14.5" r="2.1" fill="#3A3C3E" />
                </svg>
              </button>
            </div>
          </div>

          {/* Scrollable Body */}
          <div className="flex-1 overflow-y-auto bg-[#161719]">
            {/* Hero Gradient + ALL GOOD + Vehicle */}
            <div className="relative h-[292px] overflow-hidden bg-gradient-to-b from-[#4F5153] via-[#353739] to-[#161719]">
              {/* Check Status badge */}
              <button
                type="button"
                onClick={() => triggerToast('All vehicle systems normal')}
                className="relative z-20 ml-4 mt-3.5 rounded-[4px] bg-[#2D2F31]/90 px-2.5 py-1 text-[11px] font-medium text-[#E5E7EB] transition-colors hover:bg-[#3A3D40]"
              >
                Check Status
              </button>

              {/* Stacked ALL GOOD display headline behind car */}
              <div className="pointer-events-none relative z-10 mt-3 pl-3.5">
                <div className="text-[54px] font-extrabold leading-[0.92] tracking-[-0.03em] text-white">
                  {isPowerOn ? 'READY' : 'ALL'}
                  <br />
                  {isPowerOn ? 'TO GO' : 'GOOD'}
                </div>
              </div>

              {/* Studio SUV render positioned over lower-right of headline */}
              <div className="pointer-events-none absolute -right-4 bottom-0 z-10 h-[215px] w-[325px] overflow-hidden">
                {!imageFailed ? (
                  <>
                    <img
                      src="/src/assets/images/white_electric_suv_studio_1796815888038.jpg"
                      alt="White electric luxury SUV in dark studio"
                      referrerPolicy="no-referrer"
                      onError={() => setImageFailed(true)}
                      className="h-full w-full scale-[1.22] object-cover object-[50%_78%]"
                    />
                    {/* Seamless dark studio edge scrim to blend top light strip & edges */}
                    <div
                      className="absolute inset-0"
                      style={{
                        background:
                          'linear-gradient(180deg, #434547 0%, rgba(56,58,60,0.45) 26%, rgba(22,23,25,0) 48%, rgba(22,23,25,0.85) 95%, #161719 100%), linear-gradient(90deg, rgba(44,46,48,0.88) 0%, rgba(44,46,48,0) 20%)',
                      }}
                    />
                  </>
                ) : (
                  <div className="flex h-full w-full items-center justify-center rounded-lg bg-gradient-to-br from-[#2A2C2E] to-[#1A1C1E]">
                    <span className="text-xs font-medium text-zinc-400">iX xDrive50</span>
                  </div>
                )}
              </div>
            </div>

            {/* Lower Dashboard Stack */}
            <div className="px-4 pb-5">
              {/* Timestamp line */}
              <p className="mb-3 truncate text-[12px] font-normal text-[#D4D6D9]">
                {statusMessage}
              </p>

              {/* State of Charge Card */}
              <div className="mb-3 rounded-[4px] bg-[#252729] px-4 pt-4 pb-3.5">
                {/* 100% progress bar */}
                <div className="mb-3.5 h-[3.5px] w-full overflow-hidden rounded-full bg-[#3E4042]">
                  <div className="h-full w-full rounded-full bg-white" />
                </div>

                <div className="flex items-end justify-between">
                  <div className="flex items-center gap-2.5 pb-0.5">
                    <svg
                      className="h-[16px] w-[22px] text-white/80"
                      viewBox="0 0 22 16"
                      fill="none"
                      stroke="currentColor"
                      strokeWidth="1.35"
                      strokeLinecap="round"
                    >
                      <rect x="2" y="3.5" width="17" height="10" rx="1.5" />
                      <line x1="5" y1="2" x2="8" y2="2" />
                      <line x1="13" y1="2" x2="16" y2="2" />
                      <line x1="6" y1="8.5" x2="10" y2="8.5" />
                      <line x1="12" y1="8.5" x2="15" y2="8.5" />
                    </svg>
                    <span className="text-[13px] font-normal text-[#E5E7EB]">
                      State of Charge
                    </span>
                  </div>

                  <div className="flex items-baseline tabular-nums leading-none">
                    <span className="text-[22px] font-bold text-white">100</span>
                    <span className="ml-1 text-[12.5px] font-medium text-[#D1D3D6]">%</span>
                    <span className="mx-1.5 text-[13px] text-[#8C8F94]">/</span>
                    <span className="text-[22px] font-bold text-white">556</span>
                    <span className="ml-1 text-[12.5px] font-medium text-[#D1D3D6]">km</span>
                  </div>
                </div>
              </div>

              {/* REPLACED 5-BUTTON UNIT CONTROL BAR:
                  Lock/Unlock | Seat | Starter | Fuel | On/Off */}
              <div className="mb-3 grid h-[60px] grid-cols-5 items-center rounded-[4px] bg-[#252729]">
                {/* 1. Lock / Unlock */}
                <button
                  type="button"
                  onClick={() => handleControlClick('lock')}
                  title={isLocked ? 'Unlock vehicle' : 'Lock vehicle'}
                  aria-label="Lock or unlock vehicle"
                  className={`relative flex h-full flex-col items-center justify-center rounded-l-[4px] transition-colors hover:bg-white/[0.06] active:scale-95 focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-white/40 ${
                    activeHighlight === 'lock' ? 'bg-white/[0.08]' : ''
                  }`}
                >
                  <svg
                    className={`h-[22px] w-[22px] transition-colors ${
                      !isLocked ? 'text-[#60A5FA]' : 'text-white'
                    }`}
                    viewBox="0 0 24 24"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="1.65"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  >
                    <rect x="4" y="10" width="16" height="11.5" rx="2.5" />
                    <line x1="12" y1="14" x2="12" y2="17.5" />
                    {isLocked ? (
                      <path d="M8 10V7a4 4 0 0 1 8 0v3" />
                    ) : (
                      <path d="M8 10V6.5a4.1 4.1 0 0 1 8-1.2l2.5 1.2" />
                    )}
                  </svg>
                  {!isLocked && (
                    <span className="mt-1 h-[2px] w-3.5 rounded-full bg-[#60A5FA]" />
                  )}
                </button>

                {/* 2. Seat */}
                <button
                  type="button"
                  onClick={() => handleControlClick('seat')}
                  title="Seat control"
                  aria-label="Seat control"
                  className={`relative flex h-full flex-col items-center justify-center transition-colors hover:bg-white/[0.06] active:scale-95 focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-white/40 ${
                    activeHighlight === 'seat' ? 'bg-white/[0.08]' : ''
                  }`}
                >
                  <svg
                    className={`h-[22px] w-[22px] transition-colors ${
                      isSeatActive ? 'text-[#60A5FA]' : 'text-white'
                    }`}
                    viewBox="0 0 24 24"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="1.65"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  >
                    <rect x="7.2" y="2.2" width="4.6" height="3.6" rx="1.6" />
                    <path d="M6.5 7.2L5.2 17c-.2 1.8.8 2.5 2.4 2.5h10.9c1.3 0 1.7-.9 1.5-1.7-.2-1-.9-1.3-2.2-1.3h-7.3l.9-8.3c.2-1.2-.6-1.2-1.6-1.2H7.4Z" />
                    <line x1="8" y1="21.8" x2="17.5" y2="21.8" />
                  </svg>
                  {isSeatActive && (
                    <span className="mt-1 h-[2px] w-3.5 rounded-full bg-[#60A5FA]" />
                  )}
                </button>

                {/* 3. Starter */}
                <button
                  type="button"
                  onClick={() => handleControlClick('starter')}
                  title="Remote starter"
                  aria-label="Remote starter"
                  className={`relative flex h-full flex-col items-center justify-center transition-colors hover:bg-white/[0.06] active:scale-95 focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-white/40 ${
                    activeHighlight === 'starter' ? 'bg-white/[0.08]' : ''
                  }`}
                >
                  <svg
                    className={`h-[22px] w-[22px] transition-colors ${
                      isStarterActive ? 'text-[#60A5FA]' : 'text-white'
                    }`}
                    viewBox="0 0 24 24"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="1.65"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  >
                    <path d="M16.5 3.6a9.5 9.5 0 1 1-9 0" />
                    <polygon points="13.2 6.2 8.8 12.6 12.2 12.6 10.8 18 15.4 11.4 12 11.4" />
                  </svg>
                  {isStarterActive && (
                    <span className="mt-1 h-[2px] w-3.5 rounded-full bg-[#60A5FA]" />
                  )}
                </button>

                {/* 4. Fuel */}
                <button
                  type="button"
                  onClick={() => handleControlClick('fuel')}
                  title="Fuel / Energy"
                  aria-label="Fuel and energy"
                  className={`relative flex h-full flex-col items-center justify-center transition-colors hover:bg-white/[0.06] active:scale-95 focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-white/40 ${
                    activeHighlight === 'fuel' ? 'bg-white/[0.08]' : ''
                  }`}
                >
                  <svg
                    className={`h-[22px] w-[22px] transition-colors ${
                      isFuelActive ? 'text-[#60A5FA]' : 'text-white'
                    }`}
                    viewBox="0 0 24 24"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="1.65"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  >
                    <rect x="4.5" y="3.5" width="10.5" height="17.5" rx="1.8" />
                    <rect x="6.7" y="5.8" width="6.1" height="4.4" rx="0.8" />
                    <line x1="3.5" y1="21" x2="16" y2="21" />
                    <path d="M15 9h2.5c1.1 0 1.7.8 1.7 2v6.5c0 1.2-.8 2-1.9 2s-1.8-.8-1.8-2v-2" />
                    <line x1="17.2" y1="5" x2="19.6" y2="7.6" />
                  </svg>
                  {isFuelActive && (
                    <span className="mt-1 h-[2px] w-3.5 rounded-full bg-[#60A5FA]" />
                  )}
                </button>

                {/* 5. On / Off */}
                <button
                  type="button"
                  onClick={() => handleControlClick('power')}
                  title="Power On / Off"
                  aria-label="Power on or off"
                  className={`relative flex h-full flex-col items-center justify-center rounded-r-[4px] transition-colors hover:bg-white/[0.06] active:scale-95 focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-white/40 ${
                    activeHighlight === 'power' ? 'bg-white/[0.08]' : ''
                  }`}
                >
                  <svg
                    className={`h-[22px] w-[22px] transition-colors ${
                      isPowerOn ? 'text-[#60A5FA]' : 'text-white'
                    }`}
                    viewBox="0 0 24 24"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="1.65"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  >
                    <path d="M18.36 6.64a9 9 0 1 1-12.73 0" />
                    <line x1="12" y1="3.2" x2="12" y2="11.8" />
                  </svg>
                  {isPowerOn && (
                    <span className="mt-1 h-[2px] w-3.5 rounded-full bg-[#60A5FA]" />
                  )}
                </button>
              </div>

              {/* Two Feature Cards Row */}
              <div className="grid grid-cols-2 gap-3">
                <button
                  type="button"
                  onClick={() =>
                    triggerToast(
                      'Located at Karl-Dompert-Straße 7, 84130 Dingolfing'
                    )
                  }
                  className="flex h-[124px] flex-col justify-between rounded-[4px] bg-[#252729] p-3.5 text-left transition-colors hover:bg-[#2B2D30]"
                >
                  <svg
                    className="h-[22px] w-[26px] text-white"
                    viewBox="0 0 26 22"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="1.4"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  >
                    <path d="M2 16l1.5-4.5h10L15.5 16H2Z" />
                    <circle cx="17.5" cy="6.5" r="3.5" />
                    <circle cx="17.5" cy="6.5" r="1" />
                  </svg>
                  <div>
                    <div className="text-[14.5px] font-bold tracking-[-0.01em] text-white">
                      Vehicle Finder
                    </div>
                    <div className="mt-1 text-[11.5px] leading-[1.35] text-[#D1D3D6]">
                      Karl-Dompert-Straße 7,
                      <br />
                      84130 Dingolfing
                    </div>
                  </div>
                </button>

                <button
                  type="button"
                  onClick={() => triggerToast('Opening Remote 3D View...')}
                  className="flex h-[124px] flex-col justify-between rounded-[4px] bg-[#252729] p-3.5 text-left transition-colors hover:bg-[#2B2D30]"
                >
                  <svg
                    className="h-[22px] w-[26px] text-white"
                    viewBox="0 0 26 22"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="1.4"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  >
                    <rect x="6" y="5" width="13" height="9.5" rx="2" />
                    <circle cx="12.5" cy="9.8" r="2.3" />
                    <ellipse
                      cx="12.5"
                      cy="10.8"
                      rx="11.5"
                      ry="4"
                      transform="rotate(-24 12.5 10.8)"
                    />
                  </svg>
                  <div>
                    <div className="text-[14.5px] font-bold tracking-[-0.01em] text-white">
                      Remote Cameras
                    </div>
                    <div className="mt-1 text-[11.5px] leading-[1.35] text-[#D1D3D6]">
                      Remote 3D and Remote
                      <br />
                      Inside View
                    </div>
                  </div>
                </button>
              </div>
            </div>
          </div>

          {/* Floating feedback toast inside phone */}
          {toastMessage && (
            <div className="pointer-events-none absolute inset-x-4 bottom-[74px] z-30 rounded-[4px] bg-[#2F3235] px-3.5 py-2.5 text-[12px] text-white shadow-lg ring-1 ring-white/10">
              {toastMessage}
            </div>
          )}

          {/* Bottom Navigation Bar */}
          <div className="relative z-20 border-t border-[#232527] bg-[#161719] pt-1 pb-2">
            <div className="grid h-[50px] grid-cols-4 items-center">
              {[
                {
                  label: 'Vehicle',
                  icon: (
                    <svg className="h-[21px] w-[22px]" viewBox="0 0 24 22" fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round">
                      <path d="M4 15l1.5-6L8 5h8l2.5 4L20 15H4Z" />
                      <line x1="5.5" y1="10" x2="18.5" y2="10" />
                      <line x1="6" y1="15" x2="6" y2="17.5" />
                      <line x1="18" y1="15" x2="18" y2="17.5" />
                    </svg>
                  ),
                },
                {
                  label: 'Map',
                  icon: (
                    <svg className="h-[21px] w-[22px]" viewBox="0 0 24 22" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round">
                      <path d="M3 6l6-2 6 2.5 6-2v12.5l-6 2-6-2.5-6 2V6Z" />
                      <line x1="9" y1="4" x2="9" y2="16.5" />
                      <line x1="15" y1="6.5" x2="15" y2="19" />
                    </svg>
                  ),
                },
                {
                  label: 'Explore',
                  icon: (
                    <svg className="h-[21px] w-[22px]" viewBox="0 0 24 22" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round">
                      <circle cx="12" cy="11" r="8.5" />
                      <ellipse cx="12" cy="11" rx="4" ry="8.5" />
                      <line x1="3.5" y1="11" x2="20.5" y2="11" />
                    </svg>
                  ),
                },
                {
                  label: 'Profile',
                  icon: (
                    <svg className="h-[21px] w-[22px]" viewBox="0 0 24 22" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round">
                      <circle cx="12" cy="7.2" r="3.6" />
                      <path d="M5 18.5c0-3.5 3.1-5.3 7-5.3s7 1.8 7 5.3H5Z" />
                    </svg>
                  ),
                },
              ].map((item, idx) => {
                const isSelected = activeNav === idx;
                return (
                  <button
                    key={item.label}
                    type="button"
                    aria-label={item.label}
                    onClick={() => setActiveNav(idx)}
                    className={`flex h-full flex-col items-center justify-center gap-1.5 transition-colors ${
                      isSelected ? 'text-white' : 'text-[#8C8F94] hover:text-zinc-300'
                    }`}
                  >
                    {item.icon}
                    <span
                      className={`h-[2.5px] rounded-full bg-white transition-all duration-150 ${
                        isSelected ? 'w-[18px] opacity-100' : 'w-0 opacity-0'
                      }`}
                    />
                  </button>
                );
              })}
            </div>
            {/* iOS home indicator bar */}
            <div className="mx-auto mt-1 h-[4px] w-[112px] rounded-full bg-white/85" />
          </div>
        </div>
      </div>
    </div>
  );
};
