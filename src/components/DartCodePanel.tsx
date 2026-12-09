import React, { useMemo, useState } from 'react';
import { Check, Copy, Download } from 'lucide-react';
import dartSource from '../../lib/main.dart?raw';

interface DartCodePanelProps {
  onSelectControlLine?: (key: 'lock' | 'seat' | 'starter' | 'fuel' | 'power') => void;
}

const CONTROL_ITEMS: Array<{
  key: 'lock' | 'seat' | 'starter' | 'fuel' | 'power';
  order: string;
  label: string;
  painter: string;
}> = [
  { key: 'lock', order: '1', label: 'Lock / Unlock', painter: '_LockToggleIconPainter' },
  { key: 'seat', order: '2', label: 'Seat', painter: '_SeatIconPainter' },
  { key: 'starter', order: '3', label: 'Starter', painter: '_StarterIconPainter' },
  { key: 'fuel', order: '4', label: 'Fuel', painter: '_FuelIconPainter' },
  { key: 'power', order: '5', label: 'On / Off', painter: '_PowerOnOffIconPainter' },
];

export const DartCodePanel: React.FC<DartCodePanelProps> = ({
  onSelectControlLine,
}) => {
  const [copied, setCopied] = useState(false);

  const lines = useMemo(() => dartSource.split('\n'), []);

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(dartSource);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 2000);
    } catch {
      setCopied(false);
    }
  };

  const handleDownload = () => {
    const blob = new Blob([dartSource], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'main.dart';
    a.click();
    URL.revokeObjectURL(url);
  };

  return (
    <div className="flex flex-col gap-5">
      {/* Unit Control Bar Order Strip */}
      <section className="rounded-xl border border-zinc-800 bg-[#16181C] p-5">
        <div className="mb-3 flex flex-wrap items-baseline justify-between gap-2">
          <h2 className="text-sm font-semibold text-white">
            Unit Control Bar (5 Tombol Kontrol)
          </h2>
          <span className="text-xs text-zinc-400">
            Urutan kiri ke kanan · Klik untuk uji di pratinjau
          </span>
        </div>

        <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-5">
          {CONTROL_ITEMS.map((item) => (
            <button
              key={item.key}
              type="button"
              onClick={() => onSelectControlLine?.(item.key)}
              className="flex min-h-[44px] flex-col items-start justify-center rounded-lg border border-zinc-800 bg-[#1D2025] px-3 py-2 text-left transition-colors hover:border-zinc-600 hover:bg-[#23272D]"
            >
              <span className="text-[11px] font-medium text-zinc-400 tabular-nums">
                {item.order}. {item.label}
              </span>
              <span className="mt-0.5 truncate font-mono text-[11px] text-blue-400 max-w-full">
                {item.painter}
              </span>
            </button>
          ))}
        </div>
      </section>

      {/* Complete Dart / Flutter Source Viewer */}
      <section className="flex flex-col overflow-hidden rounded-xl border border-zinc-800 bg-[#141619]">
        <div className="flex flex-wrap items-center justify-between gap-3 border-b border-zinc-800 bg-[#1A1C20] px-4 py-3">
          <div className="flex items-center gap-2 text-xs text-zinc-300">
            <span className="font-mono font-medium text-white">lib/main.dart</span>
            <span aria-hidden="true" className="text-zinc-600">·</span>
            <span className="text-zinc-400 tabular-nums">{lines.length} lines</span>
            <span aria-hidden="true" className="text-zinc-600">·</span>
            <span className="text-zinc-400">Flutter Material 3 (Zero extra packages)</span>
          </div>

          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={handleDownload}
              className="inline-flex min-h-[38px] items-center gap-1.5 whitespace-nowrap shrink-0 rounded-lg border border-zinc-700 bg-zinc-800/80 px-3 py-1.5 text-xs font-medium text-zinc-200 transition-colors hover:bg-zinc-700"
            >
              <Download className="h-3.5 w-3.5" />
              Download main.dart
            </button>
            <button
              type="button"
              onClick={handleCopy}
              className="inline-flex min-h-[38px] items-center gap-1.5 whitespace-nowrap shrink-0 rounded-lg bg-white px-3.5 py-1.5 text-xs font-semibold text-zinc-950 transition-colors hover:bg-zinc-200"
            >
              {copied ? (
                <>
                  <Check className="h-3.5 w-3.5 text-emerald-600" />
                  Tersalin
                </>
              ) : (
                <>
                  <Copy className="h-3.5 w-3.5" />
                  Salin Kode Dart
                </>
              )}
            </button>
          </div>
        </div>

        <div className="max-h-[600px] overflow-auto p-4 font-mono text-[12px] leading-[1.6] text-zinc-200">
          <table className="w-full border-collapse">
            <tbody>
              {lines.map((line, index) => (
                <tr key={index} className="hover:bg-white/[0.03]">
                  <td className="w-10 select-none pr-4 text-right text-zinc-600 tabular-nums align-top">
                    {index + 1}
                  </td>
                  <td className="whitespace-pre text-zinc-200">{line || ' '}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
};
