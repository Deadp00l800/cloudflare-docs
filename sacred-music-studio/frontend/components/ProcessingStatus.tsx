"use client"

import { Loader2, CheckCircle2, XCircle, Clock } from "lucide-react"

const STEPS = [
  { key: "separating",          label: "Separating orchestral stems",       pct: [0, 35]  },
  { key: "transcribing",        label: "Transcribing to MIDI",               pct: [35, 55] },
  { key: "generating_notation", label: "Engraving sheet music (LilyPond)",   pct: [55, 88] },
  { key: "uploading",           label: "Finalizing & uploading",             pct: [88, 100] },
]

interface Props {
  status: string
  progress: number
  statusMessage: string
}

export default function ProcessingStatus({ status, progress, statusMessage }: Props) {
  const failed = status === "failed"

  return (
    <div className="card space-y-6">
      <div className="flex items-center gap-3">
        {failed ? (
          <XCircle className="w-6 h-6 text-red-500 flex-shrink-0" />
        ) : status === "complete" ? (
          <CheckCircle2 className="w-6 h-6 text-green-500 flex-shrink-0" />
        ) : (
          <Loader2 className="w-6 h-6 text-sacred-500 animate-spin flex-shrink-0" />
        )}
        <div>
          <p className="font-sans font-medium text-gray-800">{statusMessage}</p>
          {!failed && status !== "complete" && (
            <p className="font-sans text-xs text-gray-400 mt-0.5">
              Processing typically takes 3–8 minutes for a full orchestral recording.
            </p>
          )}
        </div>
      </div>

      {/* Overall progress bar */}
      <div className="space-y-1">
        <div className="progress-track">
          <div className="progress-fill" style={{ width: `${progress}%` }} />
        </div>
        <p className="font-sans text-xs text-right text-gray-400">{progress}%</p>
      </div>

      {/* Step list */}
      <div className="space-y-3">
        {STEPS.map(step => {
          const done = progress >= step.pct[1]
          const active = progress >= step.pct[0] && progress < step.pct[1]
          return (
            <div key={step.key} className="flex items-center gap-3">
              {done ? (
                <CheckCircle2 className="w-4 h-4 text-green-500 flex-shrink-0" />
              ) : active ? (
                <Loader2 className="w-4 h-4 text-sacred-500 animate-spin flex-shrink-0" />
              ) : (
                <Clock className="w-4 h-4 text-gray-300 flex-shrink-0" />
              )}
              <span className={`font-sans text-sm ${done ? "text-gray-600" : active ? "text-gray-900 font-medium" : "text-gray-400"}`}>
                {step.label}
              </span>
            </div>
          )
        })}
      </div>
    </div>
  )
}
