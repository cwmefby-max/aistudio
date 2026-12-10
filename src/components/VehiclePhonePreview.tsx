import React, { useEffect, useRef, useState } from 'react';

export type UnitControlKey = 'alarm' | 'lock' | 'seat' | 'starter' | 'fuel' | 'power';

interface VehiclePhonePreviewProps {
  activeHighlight?: UnitControlKey | null;
  onControlTriggered?: (key: UnitControlKey, mqttLog: string) => void;
}

export const VehiclePhonePreview: React.FC<VehiclePhonePreviewProps> = ({
  activeHighlight,
  onControlTriggered,
}) => {
  const [isAppConnected, setIsAppConnected] = useState(true);
  const [isDeviceOnline, setIsDeviceOnline] = useState(true);
  const [isLocked, setIsLocked] = useState(true);
  const [isRelayOn, setIsRelayOn] = useState(false);
  const [isAlarmOn, setIsAlarmOn] = useState(false);
  const [isAlarmAnimating, setIsAlarmAnimating] = useState(false);
  const [isSeatActive, setIsSeatActive] = useState(false);
  const [isStarterActive, setIsStarterActive] = useState(false);
  const [isFuelActive, setIsFuelActive] = useState(false);
  const [showSeatImage, setShowSeatImage] = useState(false);
  const [showFuelImage, setShowFuelImage] = useState(false);
  const [isStarterSliding, setIsStarterSliding] = useState(false);
  const simulatedDistanceMeters = 8;
  const [dailyTripKm, setDailyTripKm] = useState<number>(42.5);
  const [activeNav, setActiveNav] = useState<number>(0);
  const [vehicleLabelIndex, setVehicleLabelIndex] = useState(0);
  const [statusMessage, setStatusMessage] = useState('OFF');
  const [imageFailed, setImageFailed] = useState(false);
  const [previewClientId] = useState(
    () => `flutter_mefby_${Date.now().toString().slice(-6)}`
  );

  const alarmTimerRef = useRef<number | null>(null);
  const seatImageTimerRef = useRef<number | null>(null);
  const fuelImageTimerRef = useRef<number | null>(null);
  const starterSlideTimerRef = useRef<number | null>(null);

  useEffect(() => {
    const assetUrls = [
      '/assets/aistudio/off_7cb7e70a.png',
      '/assets/aistudio/on_6c1344e1.png',
      '/assets/aistudio/seat_dcb7aa10.png',
      '/assets/aistudio/fuel_02811d02.png',
      '/assets/aistudio/alarm_97266a30.png',
    ];
    assetUrls.forEach((src) => {
      const img = new window.Image();
      img.src = src;
      img.decode?.().catch(() => {});
    });

    return () => {
      if (alarmTimerRef.current) {
        window.clearTimeout(alarmTimerRef.current);
      }
      if (seatImageTimerRef.current) {
        window.clearTimeout(seatImageTimerRef.current);
      }
      if (fuelImageTimerRef.current) {
        window.clearTimeout(fuelImageTimerRef.current);
      }
      if (starterSlideTimerRef.current) {
        window.clearTimeout(starterSlideTimerRef.current);
      }
    };
  }, []);

  const isDeviceOffline = !isDeviceOnline;
  const alarmDisabled = isAlarmAnimating || isDeviceOffline;
  const lockDisabled = isRelayOn || isDeviceOffline;
  const seatDisabled = isRelayOn || isDeviceOffline;
  const starterDisabled = !isRelayOn || isDeviceOffline;
  const fuelDisabled = isRelayOn || isDeviceOffline;
  const powerDisabled = isLocked || isDeviceOffline;

  const updateStatus = (msg: string) => {
    setStatusMessage(msg);
  };

  const triggerSeatPreview = () => {
    if (seatImageTimerRef.current) window.clearTimeout(seatImageTimerRef.current);
    if (fuelImageTimerRef.current) window.clearTimeout(fuelImageTimerRef.current);
    setShowFuelImage(false);
    setShowSeatImage(true);
    seatImageTimerRef.current = window.setTimeout(() => {
      setShowSeatImage(false);
    }, 3000);
  };

  const triggerFuelPreview = () => {
    if (fuelImageTimerRef.current) window.clearTimeout(fuelImageTimerRef.current);
    if (seatImageTimerRef.current) window.clearTimeout(seatImageTimerRef.current);
    setShowSeatImage(false);
    setShowFuelImage(true);
    fuelImageTimerRef.current = window.setTimeout(() => {
      setShowFuelImage(false);
    }, 3000);
  };

  const triggerAlarm = () => {
    if (alarmDisabled) {
      if (isDeviceOffline) updateStatus('ESP32 OFFLINE');
      return;
    }

    onControlTriggered?.('alarm', 'ALARM');
    updateStatus('ALARM');
    setIsAlarmAnimating(true);

    let step = 0;
    const maxSteps = 60; // 30 full blink cycles (600ms red/alarm.png, 100ms white/base)
    const tick = () => {
      if (step >= maxSteps) {
        setIsAlarmOn(false);
        setIsAlarmAnimating(false);
        return;
      }
      const nextOn = step % 2 === 0;
      setIsAlarmOn(nextOn);
      step += 1;
      alarmTimerRef.current = window.setTimeout(tick, nextOn ? 600 : 100);
    };
    tick();
  };

  const handleLockToggle = () => {
    if (lockDisabled) {
      updateStatus(isDeviceOffline ? 'ESP32 OFFLINE' : 'MATIKAN UNIT (OFF)');
      return;
    }
    const nextLocked = !isLocked;
    setIsLocked(nextLocked);
    const label = nextLocked ? 'LOCKED' : 'UNLOCKED';
    onControlTriggered?.('lock', label);
    updateStatus(label);
  };

  const handlePowerToggle = () => {
    if (powerDisabled) {
      updateStatus(isDeviceOffline ? 'ESP32 OFFLINE' : 'UNLOCK DULU');
      return;
    }
    const nextRelay = !isRelayOn;
    if (nextRelay) {
      if (seatImageTimerRef.current) window.clearTimeout(seatImageTimerRef.current);
      if (fuelImageTimerRef.current) window.clearTimeout(fuelImageTimerRef.current);
      setShowSeatImage(false);
      setShowFuelImage(false);
    } else {
      if (starterSlideTimerRef.current) window.clearTimeout(starterSlideTimerRef.current);
      setIsStarterSliding(false);
    }
    setIsRelayOn(nextRelay);
    const label = nextRelay ? 'ON' : 'OFF';
    onControlTriggered?.('power', label);
    updateStatus(label);
  };

  const triggerStarterSlide = () => {
    if (isStarterSliding) return;
    setIsStarterSliding(true);
    if (starterSlideTimerRef.current) window.clearTimeout(starterSlideTimerRef.current);
    starterSlideTimerRef.current = window.setTimeout(() => {
      setIsStarterSliding(false);
    }, 1600);
  };

  const handleHoldStart = (key: 'seat' | 'starter' | 'fuel') => {
    if (key === 'seat') {
      if (seatDisabled) {
        updateStatus(isDeviceOffline ? 'ESP32 OFFLINE' : 'MATIKAN UNIT (OFF)');
        return;
      }
      setIsSeatActive(true);
      triggerSeatPreview();
      onControlTriggered?.('seat', 'SEAT');
      updateStatus('SEAT');
    } else if (key === 'starter') {
      if (starterDisabled) {
        updateStatus(isDeviceOffline ? 'ESP32 OFFLINE' : 'NYALAKAN UNIT (ON)');
        return;
      }
      setIsStarterActive(true);
      triggerStarterSlide();
      setDailyTripKm((prev) => Number((prev + 0.1).toFixed(1)));
      onControlTriggered?.('starter', 'STARTER');
      updateStatus('STARTER');
    } else if (key === 'fuel') {
      if (fuelDisabled) {
        updateStatus(isDeviceOffline ? 'ESP32 OFFLINE' : 'MATIKAN UNIT (OFF)');
        return;
      }
      setIsFuelActive(true);
      triggerFuelPreview();
      onControlTriggered?.('fuel', 'FUEL');
      updateStatus('FUEL');
    }
  };

  const handleHoldEnd = (key: 'seat' | 'starter' | 'fuel') => {
    if (key === 'seat') setIsSeatActive(false);
    if (key === 'starter') setIsStarterActive(false);
    if (key === 'fuel') setIsFuelActive(false);
  };

  const activeVehicleKey: 'off' | 'on' | 'seat' | 'fuel' | 'alarm' = isAlarmOn
    ? 'alarm'
    : isRelayOn
    ? 'on'
    : showSeatImage
    ? 'seat'
    : showFuelImage
    ? 'fuel'
    : 'off';

  const vehicleAssets: Array<{
    key: 'off' | 'on' | 'seat' | 'fuel' | 'alarm';
    src: string;
    alt: string;
  }> = [
    { key: 'off', src: '/assets/aistudio/off_7cb7e70a.png', alt: 'Aerox 155 VVA OFF' },
    { key: 'on', src: '/assets/aistudio/on_6c1344e1.png', alt: 'Aerox 155 VVA ON' },
    { key: 'seat', src: '/assets/aistudio/seat_dcb7aa10.png', alt: 'Aerox 155 VVA Seat Open' },
    { key: 'fuel', src: '/assets/aistudio/fuel_02811d02.png', alt: 'Aerox 155 VVA Fuel Open' },
    { key: 'alarm', src: '/assets/aistudio/alarm_97266a30.png', alt: 'Aerox 155 VVA Alarm Blink' },
  ];

  const formattedDistance =
    simulatedDistanceMeters < 1000
      ? `${Math.round(simulatedDistanceMeters)} m`
      : `${(simulatedDistanceMeters / 1000).toFixed(1)} km`;

  const rangeOutlineColor =
    simulatedDistanceMeters <= 500
      ? '#60A5FA'
      : simulatedDistanceMeters < 1000
      ? '#FACC15'
      : '#FF7675';

  const rangeTextColorClass =
    simulatedDistanceMeters >= 1000 ? 'text-[#FF7675]' : 'text-white';

  // Logic sinyal: APP untuk MQTT App, BIKE untuk MQTT ESP32
  const appSignalHealthy = isAppConnected;
  const bikeSignalHealthy = isDeviceOnline;

  const bikeDotCoords =
    simulatedDistanceMeters <= 500
      ? { cx: 68, cy: 67 }
      : simulatedDistanceMeters < 1000
      ? { cx: 154, cy: 67 }
      : { cx: 164, cy: 13 };

  const heroLines: string[] = isAlarmAnimating
    ? ['ALARM', 'ACTIVE']
    : isDeviceOffline
    ? ['UNIT', 'OFFLINE']
    : showSeatImage
    ? ['STORE', 'YOUR', 'ITEMS']
    : showFuelImage
    ? ['READY', 'TO', 'REFUEL']
    : isRelayOn
    ? ['READY', 'TO GO']
    : isLocked
    ? ['UNLOCK', 'YOUR', 'BIKE']
    : ['ALL', 'GOOD'];

  const isDimmedLockedBike =
    isLocked &&
    !isAlarmAnimating &&
    !isRelayOn &&
    !showSeatImage &&
    !showFuelImage;

  return (
    <div className="mx-auto flex w-full max-w-[378px] flex-col gap-3 select-none">
      {/* Hardware link simulator bar above phone */}
      <div className="flex items-center justify-between gap-2 rounded-lg border border-zinc-800 bg-[#16181C] px-3 py-2 text-xs">
        <span className="truncate text-zinc-400">Simulasi Link MQTT</span>
        <div className="flex items-center gap-1.5">
          <button
            type="button"
            onClick={() => {
              const next = !isAppConnected;
              setIsAppConnected(next);
              updateStatus(next ? 'APP MQTT ON' : 'APP MQTT OFF');
            }}
            className={`min-h-[30px] rounded-md px-2 py-1 text-[11px] font-semibold transition-colors ${
              isAppConnected
                ? 'bg-[#60A5FA]/15 text-[#60A5FA] hover:bg-[#60A5FA]/25'
                : 'bg-[#FF7675]/15 text-[#FF7675] hover:bg-[#FF7675]/25'
            }`}
          >
            {isAppConnected ? 'App ON' : 'App OFF'}
          </button>
          <button
            type="button"
            onClick={() => {
              const next = !isDeviceOnline;
              setIsDeviceOnline(next);
              setStatusMessage(
                next ? (isRelayOn ? 'ON' : 'OFF') : 'ESP32 OFFLINE'
              );
            }}
            className={`min-h-[30px] rounded-md px-2 py-1 text-[11px] font-semibold transition-colors ${
              isDeviceOnline
                ? 'bg-[#60A5FA]/15 text-[#60A5FA] hover:bg-[#60A5FA]/25'
                : 'bg-[#FF7675]/15 text-[#FF7675] hover:bg-[#FF7675]/25'
            }`}
          >
            {isDeviceOnline ? 'ESP32 Online' : 'ESP32 Offline'}
          </button>
        </div>
      </div>

      {/* Crisp white device shell */}
      <div className="rounded-[44px] bg-[#F3F4F6] p-[10px] shadow-[0_28px_70px_-15px_rgba(0,0,0,0.75)] ring-1 ring-white/20">
        <div className="relative flex h-[760px] flex-col overflow-hidden rounded-[35px] bg-[#161719] text-white">
          {/* Fullscreen Top App Bar (no system status bar) */}
          <div className="relative z-20 border-b border-[#2B2D2F] bg-[#3A3C3E] pt-2">
            {/* App Header: Alarm Bell (top-left) | Vehicle Title | Connection Car Icon */}
            <div className="flex h-[50px] items-center justify-between px-4">
              <button
                type="button"
                onClick={triggerAlarm}
                title="Trigger Alarm (iot/alarm)"
                aria-label="Trigger Alarm"
                className={`flex h-11 w-11 items-center justify-center rounded-md hover:bg-white/10 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/40 ${
                  alarmDisabled && !isAlarmOn ? 'opacity-40' : 'opacity-100'
                } ${activeHighlight === 'alarm' ? 'bg-white/15' : ''} ${
                  isAlarmOn ? 'text-[#FF7675]' : 'text-white'
                }`}
              >
                <svg
                  className="h-[21px] w-[21px]"
                  viewBox="0 0 24 24"
                  fill={isAlarmOn ? 'currentColor' : 'none'}
                  stroke="currentColor"
                  strokeWidth="1.5"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                >
                  <path d="M18 8a6 6 0 0 0-12 0c0 7-3 9-3 9h18s-3-2-3-9" />
                  <path d="M13.73 21a2 2 0 0 1-3.46 0" />
                </svg>
              </button>

              <button
                type="button"
                onClick={() => setVehicleLabelIndex((v) => (v + 1) % 2)}
                className="text-[15.5px] font-bold tracking-[-0.015em] text-white"
              >
                {vehicleLabelIndex === 0 ? 'Aerox 155 VVA' : 'W 3601 QY'}
              </button>

              <button
                type="button"
                onClick={() =>
                  updateStatus(
                    isAppConnected
                      ? isDeviceOnline
                        ? 'MQTT ONLINE'
                        : 'ESP32 OFFLINE'
                      : 'MQTT OFFLINE'
                  )
                }
                aria-label="MQTT connection status"
                className={`flex h-11 w-11 items-center justify-center rounded-md transition-colors hover:bg-white/10 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-white/40 ${
                  isDeviceOffline || !isAppConnected ? 'text-[#FF7675]' : 'text-white/95'
                }`}
              >
                <svg
                  className="h-[21px] w-[21px]"
                  viewBox="0 0 24 24"
                  fill="none"
                  stroke="currentColor"
                  strokeWidth="1.45"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                >
                  <rect x="6" y="6" width="12" height="12" rx="2" />
                  <rect x="9.5" y="9.5" width="5" height="5" rx="0.8" />
                  <line x1="9" y1="2.8" x2="9" y2="6" />
                  <line x1="12" y1="2.8" x2="12" y2="6" />
                  <line x1="15" y1="2.8" x2="15" y2="6" />
                  <line x1="9" y1="18" x2="9" y2="21.2" />
                  <line x1="12" y1="18" x2="12" y2="21.2" />
                  <line x1="15" y1="18" x2="15" y2="21.2" />
                  <line x1="2.8" y1="9" x2="6" y2="9" />
                  <line x1="2.8" y1="12" x2="6" y2="12" />
                  <line x1="2.8" y1="15" x2="6" y2="15" />
                  <line x1="18" y1="9" x2="21.2" y2="9" />
                  <line x1="18" y1="12" x2="21.2" y2="12" />
                  <line x1="18" y1="15" x2="21.2" y2="15" />
                </svg>
              </button>
            </div>
          </div>

          {/* Fullscreen Proportional Body */}
          <div className="flex flex-1 flex-col overflow-y-auto bg-[#161719]">
            {activeNav === 0 ? (
              <div className="flex flex-1 flex-col justify-between">
                {/* Hero Gradient + ALL GOOD + Vehicle (expands proportionally) */}
                <div className="relative min-h-[290px] flex-1 overflow-hidden bg-gradient-to-b from-[#4F5153] via-[#353739] to-[#161719]">
                  {/* Giant stacked display headline behind motorcycle layer */}
                  <div className="pointer-events-none absolute top-3.5 left-4 z-[5]">
                    <div
                      className={`whitespace-nowrap text-[48px] font-extrabold leading-[0.92] tracking-[-0.03em] ${
                        isAlarmOn ? 'text-[#FF7675]' : 'text-white'
                      }`}
                    >
                      {heroLines.map((line, index) => (
                        <React.Fragment key={`${line}-${index}`}>
                          {index > 0 && <br />}
                          {line}
                        </React.Fragment>
                      ))}
                    </div>
                  </div>

                  {/* Top-right Real-time Telemetry HUD (pure display only, non-clickable, no popup) */}
                  <div
                    aria-label={`Range ke ESP32 ${formattedDistance}`}
                    className="pointer-events-none absolute top-3.5 right-2.5 z-20 h-[88px] w-[170px] select-none"
                  >
                    {/* Sleek horizontal circuit SVG with tall NE hairpin & strictly 2 pulsing dots */}
                    <svg
                      viewBox="0 0 176 88"
                      className="absolute inset-0 h-full w-full overflow-visible"
                    >
                      {/* Outer range glow stroke */}
                      <path
                        d="M40 41 L120 41 C132 41 138 33 146 22 C152 13 158 10 164 13 C169 16 168 25 162 35 C158 42 158 46 163 52 C169 58 166 67 154 67 L64 67 C54 67 49 74 38 74 C31 74 24 75 17 79 C9 82 6 76 12 68 L26 49 C31 43 34 41 40 41 Z"
                        fill="none"
                        stroke={rangeOutlineColor}
                        strokeOpacity="0.28"
                        strokeWidth="7.4"
                        strokeLinecap="round"
                        strokeLinejoin="round"
                      />
                      {/* Dark outer casing border matching reference track look */}
                      <path
                        d="M40 41 L120 41 C132 41 138 33 146 22 C152 13 158 10 164 13 C169 16 168 25 162 35 C158 42 158 46 163 52 C169 58 166 67 154 67 L64 67 C54 67 49 74 38 74 C31 74 24 75 17 79 C9 82 6 76 12 68 L26 49 C31 43 34 41 40 41 Z"
                        fill="none"
                        stroke="#101214"
                        strokeWidth="5.4"
                        strokeLinecap="round"
                        strokeLinejoin="round"
                      />
                      {/* Crisp silver-white track surface ribbon */}
                      <path
                        d="M40 41 L120 41 C132 41 138 33 146 22 C152 13 158 10 164 13 C169 16 168 25 162 35 C158 42 158 46 163 52 C169 58 166 67 154 67 L64 67 C54 67 49 74 38 74 C31 74 24 75 17 79 C9 82 6 76 12 68 L26 49 C31 43 34 41 40 41 Z"
                        fill="none"
                        stroke="#DDE1E6"
                        strokeWidth="3.1"
                        strokeLinecap="round"
                        strokeLinejoin="round"
                      />

                      {/* Dot 1: APP pulsing dot on top straight */}
                      <circle
                        cx="64"
                        cy="41"
                        r="3.8"
                        fill={appSignalHealthy ? rangeOutlineColor : '#FF7675'}
                        className="animate-hud-pulse"
                      />
                      <circle cx="64" cy="41" r="3.8" fill="#161719" />
                      <circle
                        cx="64"
                        cy="41"
                        r="2.7"
                        fill={appSignalHealthy ? rangeOutlineColor : '#FF7675'}
                      />

                      {/* Dot 2: BIKE pulsing dot along lower straight / NE hairpin */}
                      <circle
                        cx={bikeDotCoords.cx}
                        cy={bikeDotCoords.cy}
                        r="3.8"
                        fill={bikeSignalHealthy ? rangeOutlineColor : '#FF7675'}
                        className="animate-hud-pulse-delay"
                      />
                      <circle cx={bikeDotCoords.cx} cy={bikeDotCoords.cy} r="3.8" fill="#161719" />
                      <circle
                        cx={bikeDotCoords.cx}
                        cy={bikeDotCoords.cy}
                        r="2.7"
                        fill={bikeSignalHealthy ? rangeOutlineColor : '#FF7675'}
                      />
                    </svg>

                    {/* Top-left side-by-side telemetry: RANGE & DAILY shifted down slightly */}
                    <div className="absolute top-[6px] left-[9px] flex items-start gap-3 leading-none">
                      <div className="flex flex-col">
                        <span
                          className={`text-[8px] font-semibold tracking-[0.035em] ${
                            simulatedDistanceMeters >= 1000
                              ? 'text-[#FF7675]'
                              : 'text-[#B4B8BE]'
                          }`}
                        >
                          RANGE:
                        </span>
                        <span
                          className={`mt-[1px] text-[13.5px] font-extrabold tabular-nums ${rangeTextColorClass}`}
                        >
                          {formattedDistance}
                        </span>
                      </div>

                      <div className="flex flex-col">
                        <span className="text-[8px] font-semibold tracking-[0.035em] text-[#B4B8BE]">
                          DAILY:
                        </span>
                        <span className="mt-[1px] text-[13.5px] font-extrabold tabular-nums text-white">
                          {dailyTripKm.toFixed(1)} km
                        </span>
                      </div>
                    </div>

                    {/* Bottom-right inline MQTT link row shifted left away from screen edge */}
                    <div className="absolute right-[14px] bottom-0 flex items-center gap-1 leading-none">
                      <span className="text-[8px] font-semibold tracking-[0.03em] text-[#B4B8BE]">
                        MQTT
                      </span>
                      <span className="ml-0.5 inline-flex items-center gap-0.5">
                        <svg className="h-[9px] w-[11px]" viewBox="0 0 11 9">
                          <rect
                            x="0"
                            y="5.5"
                            width="2.4"
                            height="3.5"
                            rx="0.6"
                            fill={appSignalHealthy ? '#60A5FA' : '#FF7675'}
                          />
                          <rect
                            x="3.8"
                            y="3"
                            width="2.4"
                            height="6"
                            rx="0.6"
                            fill={appSignalHealthy ? '#60A5FA' : '#4B5563'}
                          />
                          <rect
                            x="7.6"
                            y="0"
                            width="2.4"
                            height="9"
                            rx="0.6"
                            fill={appSignalHealthy ? '#60A5FA' : '#4B5563'}
                          />
                        </svg>
                        <span
                          className={`text-[8.5px] font-bold ${
                            appSignalHealthy ? 'text-white' : 'text-[#FF7675]'
                          }`}
                        >
                          APP
                        </span>
                      </span>
                      <span className="text-[8.5px] font-semibold text-[#8C8F94]">/</span>
                      <span className="inline-flex items-center gap-0.5">
                        <svg className="h-[9px] w-[11px]" viewBox="0 0 11 9">
                          <rect
                            x="0"
                            y="5.5"
                            width="2.4"
                            height="3.5"
                            rx="0.6"
                            fill={bikeSignalHealthy ? '#60A5FA' : '#FF7675'}
                          />
                          <rect
                            x="3.8"
                            y="3"
                            width="2.4"
                            height="6"
                            rx="0.6"
                            fill={bikeSignalHealthy ? '#60A5FA' : '#4B5563'}
                          />
                          <rect
                            x="7.6"
                            y="0"
                            width="2.4"
                            height="9"
                            rx="0.6"
                            fill={bikeSignalHealthy ? '#60A5FA' : '#4B5563'}
                          />
                        </svg>
                        <span
                          className={`text-[8.5px] font-bold ${
                            bikeSignalHealthy ? 'text-white' : 'text-[#FF7675]'
                          }`}
                        >
                          BIKE
                        </span>
                      </span>
                    </div>
                  </div>

                  <div
                    className={`pointer-events-none absolute -right-1 bottom-1 z-10 h-[230px] w-[352px] overflow-visible ${
                      isStarterSliding ? 'animate-starter-ride' : ''
                    }`}
                  >
                    <div
                      className={`relative h-full w-full transition-opacity duration-200 ${
                        isDimmedLockedBike ? 'opacity-45' : 'opacity-100'
                      }`}
                    >
                      {!imageFailed ? (
                        vehicleAssets.map((asset) => (
                          <img
                            key={asset.key}
                            src={asset.src}
                            alt={asset.alt}
                            loading="eager"
                            decoding="sync"
                            referrerPolicy="no-referrer"
                            onError={() => setImageFailed(true)}
                            className={`absolute inset-0 h-full w-full object-contain object-bottom ${
                              activeVehicleKey === asset.key ? 'opacity-100' : 'opacity-0'
                            }`}
                          />
                        ))
                      ) : (
                        <div className="flex h-full w-full items-center justify-center rounded-lg bg-gradient-to-br from-[#2A2C2E] to-[#1A1C1E]">
                          <span className="text-xs font-medium text-zinc-400">
                            Aerox 155 VVA
                          </span>
                        </div>
                      )}
                    </div>
                  </div>
                </div>

                {/* Lower Dashboard Stack */}
                <div className="px-4 pb-5">
                  <p
                    className={`mb-3 truncate text-[12px] font-normal ${
                      isDeviceOffline ? 'text-[#FF7675]' : 'text-[#D4D6D9]'
                    }`}
                  >
                    {statusMessage}
                  </p>

                  {/* State of Charge Card */}
                  <div className="mb-3 rounded-[4px] bg-[#252729] px-4 pt-4 pb-3.5">
                    <div className="mb-3.5 h-[3.5px] w-full overflow-hidden rounded-full bg-[#3E4042]">
                      <div
                        className={`h-full w-[85%] rounded-full transition-colors ${
                          isDeviceOffline ? 'bg-[#8C8F94]' : 'bg-white'
                        }`}
                      />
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
                        <span className="text-[22px] font-bold text-white">85</span>
                        <span className="ml-1 text-[12.5px] font-medium text-[#D1D3D6]">%</span>
                        <span className="mx-1.5 text-[13px] text-[#8C8F94]">/</span>
                        <span className="text-[22px] font-bold text-white">12.8</span>
                        <span className="ml-1 text-[12.5px] font-medium text-[#D1D3D6]">V</span>
                      </div>
                    </div>
                  </div>

                  {/* 5-BUTTON UNIT CONTROL BAR WITH REPO SAFETY INTERLOCKS:
                      1. Lock/Unlock | 2. Seat (Hold) | 3. Starter (Hold) | 4. Fuel (Hold) | 5. On/Off */}
                  <div className="mb-3 grid h-[60px] grid-cols-5 items-center rounded-[4px] bg-[#252729]">
                    {/* 1. Lock / Unlock */}
                    <button
                      type="button"
                      onClick={handleLockToggle}
                      title="Lock / Unlock (iot/lock)"
                      aria-label="Lock or unlock vehicle"
                      className={`relative flex h-full flex-col items-center justify-center rounded-l-[4px] transition-all hover:bg-white/[0.06] active:scale-95 ${
                        lockDisabled ? 'opacity-35' : 'opacity-100'
                      } ${activeHighlight === 'lock' ? 'bg-white/[0.08]' : ''}`}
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
                      {!isLocked && !lockDisabled && (
                        <span className="mt-1 h-[2px] w-3.5 rounded-full bg-[#60A5FA]" />
                      )}
                    </button>

                    {/* 2. Seat (Hold trigger) */}
                    <button
                      type="button"
                      onMouseDown={() => handleHoldStart('seat')}
                      onMouseUp={() => handleHoldEnd('seat')}
                      onMouseLeave={() => handleHoldEnd('seat')}
                      onTouchStart={() => handleHoldStart('seat')}
                      onTouchEnd={() => handleHoldEnd('seat')}
                      title="Seat (iot/seat)"
                      aria-label="Open seat"
                      className={`relative flex h-full flex-col items-center justify-center transition-all hover:bg-white/[0.06] active:scale-95 ${
                        seatDisabled ? 'opacity-35' : 'opacity-100'
                      } ${activeHighlight === 'seat' ? 'bg-white/[0.08]' : ''}`}
                    >
                      <svg
                        className={`h-[22px] w-[22px] transition-colors ${
                          isSeatActive ? 'text-[#FF7675]' : 'text-white'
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
                    </button>

                    {/* 3. Starter (Hold trigger, enabled only when Relay ON) */}
                    <button
                      type="button"
                      onMouseDown={() => handleHoldStart('starter')}
                      onMouseUp={() => handleHoldEnd('starter')}
                      onMouseLeave={() => handleHoldEnd('starter')}
                      onTouchStart={() => handleHoldStart('starter')}
                      onTouchEnd={() => handleHoldEnd('starter')}
                      title="Starter (iot/starter)"
                      aria-label="Engine starter"
                      className={`relative flex h-full flex-col items-center justify-center transition-all hover:bg-white/[0.06] active:scale-95 ${
                        starterDisabled ? 'opacity-35' : 'opacity-100'
                      } ${activeHighlight === 'starter' ? 'bg-white/[0.08]' : ''}`}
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
                    </button>

                    {/* 4. Fuel (Hold trigger) */}
                    <button
                      type="button"
                      onMouseDown={() => handleHoldStart('fuel')}
                      onMouseUp={() => handleHoldEnd('fuel')}
                      onMouseLeave={() => handleHoldEnd('fuel')}
                      onTouchStart={() => handleHoldStart('fuel')}
                      onTouchEnd={() => handleHoldEnd('fuel')}
                      title="Fuel (iot/fuel)"
                      aria-label="Open fuel cap"
                      className={`relative flex h-full flex-col items-center justify-center transition-all hover:bg-white/[0.06] active:scale-95 ${
                        fuelDisabled ? 'opacity-35' : 'opacity-100'
                      } ${activeHighlight === 'fuel' ? 'bg-white/[0.08]' : ''}`}
                    >
                      <svg
                        className={`h-[22px] w-[22px] transition-colors ${
                          isFuelActive ? 'text-[#FF7675]' : 'text-white'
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
                    </button>

                    {/* 5. On / Off (enabled only when UNLOCKED) */}
                    <button
                      type="button"
                      onClick={handlePowerToggle}
                      title="Power On / Off (iot/power)"
                      aria-label="Power on or off"
                      className={`relative flex h-full flex-col items-center justify-center rounded-r-[4px] transition-all hover:bg-white/[0.06] active:scale-95 ${
                        powerDisabled ? 'opacity-35' : 'opacity-100'
                      } ${activeHighlight === 'power' ? 'bg-white/[0.08]' : ''}`}
                    >
                      <svg
                        className={`h-[22px] w-[22px] transition-colors ${
                          isRelayOn ? 'text-[#60A5FA]' : 'text-white'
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
                      {isRelayOn && !powerDisabled && (
                        <span className="mt-1 h-[2px] w-3.5 rounded-full bg-[#60A5FA]" />
                      )}
                    </button>
                  </div>

                  {/* Feature Cards Row */}
                  <div className="grid grid-cols-2 gap-3">
                    <button
                      type="button"
                      onClick={() => setActiveNav(1)}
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
                          Live GPS Map
                          <br />
                          &amp; Geocoding
                        </div>
                      </div>
                    </button>

                    <button
                      type="button"
                      onClick={() => setActiveNav(2)}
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
                          Unit Telemetry
                        </div>
                        <div className="mt-1 text-[11.5px] leading-[1.35] text-[#D1D3D6]">
                          APP: {isAppConnected ? 'Connected' : 'Offline'}
                          <br />
                          ESP: {isDeviceOnline ? 'Online' : 'Offline'}
                        </div>
                      </div>
                    </button>
                  </div>
                </div>
              </div>
            ) : activeNav === 1 ? (
              <div className="flex h-full flex-col justify-between bg-[#1B1D20] p-4">
                <div className="rounded-[4px] bg-[#252729] p-3.5 text-xs text-zinc-200">
                  Live GPS Map · FlutterMap + Geolocator aktif di APK
                </div>
                <div className="flex flex-1 items-center justify-center">
                  <div className="text-center">
                    <div className="mx-auto mb-3 flex h-12 w-12 items-center justify-center rounded-full bg-[#FF7675]/20 text-[#FF7675]">
                      <svg className="h-6 w-6" viewBox="0 0 24 24" fill="currentColor">
                        <path d="M12 2C8.13 2 5 5.13 5 9c0 5.25 7 13 7 13s7-7.75 7-13c0-3.87-3.13-7-7-7zm0 9.5a2.5 2.5 0 0 1 0-5 2.5 2.5 0 0 1 0 5z" />
                      </svg>
                    </div>
                    <p className="text-sm font-semibold text-white">Peta GPS Kendaraan</p>
                    <p className="mt-1 text-xs text-zinc-400">
                      Menggunakan CartoDB Dark Tiles dari repo Anda
                    </p>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => setActiveNav(0)}
                  className="h-11 rounded-[4px] bg-white text-xs font-bold text-zinc-950"
                >
                  Kembali ke Kontrol Unit
                </button>
              </div>
            ) : (
              <div className="p-4">
                <h3 className="mb-3 text-base font-bold text-white">
                  {activeNav === 2 ? 'MQTT Telemetry' : 'Broker Settings'}
                </h3>
                <div className="space-y-2 text-xs">
                  <div className="flex justify-between gap-2 rounded-[4px] bg-[#252729] p-3">
                    <span className="shrink-0 text-zinc-400">Broker</span>
                    <span className="truncate font-mono text-white">
                      sf1d606c.ala.asia-southeast1.emqxsl.com:8084
                    </span>
                  </div>
                  <div className="flex justify-between gap-2 rounded-[4px] bg-[#252729] p-3">
                    <span className="shrink-0 text-zinc-400">Protocol</span>
                    <span className="font-mono text-white">MQTT over WSS / TLS</span>
                  </div>
                  <div className="flex justify-between gap-2 rounded-[4px] bg-[#252729] p-3">
                    <span className="shrink-0 text-zinc-400">App Client ID</span>
                    <span className="font-mono text-white">{previewClientId}</span>
                  </div>
                  <div className="flex justify-between gap-2 rounded-[4px] bg-[#252729] p-3">
                    <span className="shrink-0 text-zinc-400">ESP32 Client ID</span>
                    <span className="font-mono text-white">ESP32_Smartlock_Mefby</span>
                  </div>
                  <div className="flex justify-between rounded-[4px] bg-[#252729] p-3">
                    <span className="text-zinc-400">Lock State</span>
                    <span className="font-semibold text-white">
                      {isLocked ? 'LOCKED' : 'UNLOCK'}
                    </span>
                  </div>
                  <div className="flex justify-between rounded-[4px] bg-[#252729] p-3">
                    <span className="text-zinc-400">Relay Power</span>
                    <span className="font-semibold text-white">
                      {isRelayOn ? 'ON' : 'OFF'}
                    </span>
                  </div>
                </div>
              </div>
            )}
          </div>

          {/* Bottom Navigation Bar (flush to bottom edge without Android nav bar) */}
          <div className="relative z-20 border-t border-[#232527] bg-[#161719]">
            <div className="grid h-[58px] grid-cols-4 items-center">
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
                  label: 'Telemetry',
                  icon: (
                    <svg className="h-[21px] w-[22px]" viewBox="0 0 24 22" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round">
                      <circle cx="12" cy="11" r="8.5" />
                      <ellipse cx="12" cy="11" rx="4" ry="8.5" />
                      <line x1="3.5" y1="11" x2="20.5" y2="11" />
                    </svg>
                  ),
                },
                {
                  label: 'Settings',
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
          </div>
        </div>
      </div>
    </div>
  );
};
