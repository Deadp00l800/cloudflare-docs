"use client"

import { useState, useRef, useEffect } from "react"
import { Play, Pause, Download, FileText, FileAudio } from "lucide-react"

interface Stem {
  stem_key: string
  label: string
  audio_url: string
  midi_url?: string
  musicxml_url?: string
  pdf_url?: string
}

interface Props {
  stem: Stem
  index: number
}

const STEM_COLORS: Record<string, string> = {
  vocals: "bg-purple-100 border-purple-300 text-purple-800",
  bass:   "bg-blue-100 border-blue-300 text-blue-800",
  drums:  "bg-orange-100 border-orange-300 text-orange-800",
  piano:  "bg-yellow-100 border-yellow-300 text-yellow-800",
  guitar: "bg-teal-100 border-teal-300 text-teal-800",
  other:  "bg-green-100 border-green-300 text-green-800",
}

const STEM_ICONS: Record<string, string> = {
  vocals: "🎤",
  bass:   "🎻",
  drums:  "🥁",
  piano:  "🎹",
  guitar: "🎶",
  other:  "🎼",
}

export default function StemPlayer({ stem, index }: Props) {
  const [playing, setPlaying] = useState(false)
  const [progress, setProgress] = useState(0)
  const [duration, setDuration] = useState(0)
  const audioRef = useRef<HTMLAudioElement>(null)

  useEffect(() => {
    const audio = audioRef.current
    if (!audio) return

    const onTimeUpdate = () => setProgress(audio.currentTime)
    const onDurationChange = () => setDuration(audio.duration)
    const onEnded = () => setPlaying(false)

    audio.addEventListener("timeupdate", onTimeUpdate)
    audio.addEventListener("durationchange", onDurationChange)
    audio.addEventListener("ended", onEnded)
    return () => {
      audio.removeEventListener("timeupdate", onTimeUpdate)
      audio.removeEventListener("durationchange", onDurationChange)
      audio.removeEventListener("ended", onEnded)
    }
  }, [])

  function togglePlay() {
    const audio = audioRef.current
    if (!audio) return
    if (playing) {
      audio.pause()
    } else {
      audio.play()
    }
    setPlaying(p => !p)
  }

  function seek(e: React.ChangeEvent<HTMLInputElement>) {
    const audio = audioRef.current
    if (!audio) return
    const t = Number(e.target.value)
    audio.currentTime = t
    setProgress(t)
  }

  function fmt(s: number) {
    const m = Math.floor(s / 60)
    const sec = Math.floor(s % 60)
    return `${m}:${sec.toString().padStart(2, "0")}`
  }

  const colorClass = STEM_COLORS[stem.stem_key] ?? "bg-gray-100 border-gray-300 text-gray-800"
  const icon = STEM_ICONS[stem.stem_key] ?? "🎵"

  return (
    <div className="stem-card">
      <audio ref={audioRef} src={stem.audio_url} preload="metadata" />

      {/* Header */}
      <div className="flex items-center gap-3">
        <span className={`text-sm font-sans font-semibold px-3 py-1 rounded-full border ${colorClass}`}>
          {icon} {stem.label}
        </span>
      </div>

      {/* Waveform / Progress */}
      <div className="space-y-1">
        <input
          type="range"
          min={0}
          max={duration || 1}
          step={0.1}
          value={progress}
          onChange={seek}
          className="w-full h-2 accent-sacred-500 cursor-pointer"
        />
        <div className="flex justify-between font-sans text-xs text-gray-400">
          <span>{fmt(progress)}</span>
          <span>{fmt(duration)}</span>
        </div>
      </div>

      {/* Controls */}
      <div className="flex items-center gap-3 flex-wrap">
        <button onClick={togglePlay} className="btn-primary px-5 py-2.5">
          {playing ? <Pause className="w-4 h-4" /> : <Play className="w-4 h-4" />}
          {playing ? "Pause" : "Play"}
        </button>

        <a href={stem.audio_url} download className="btn-secondary px-4 py-2.5 text-sm">
          <FileAudio className="w-4 h-4" /> WAV
        </a>

        {stem.midi_url && (
          <a href={stem.midi_url} download className="btn-secondary px-4 py-2.5 text-sm">
            <Download className="w-4 h-4" /> MIDI
          </a>
        )}

        {stem.pdf_url && (
          <a href={stem.pdf_url} target="_blank" rel="noreferrer" className="btn-secondary px-4 py-2.5 text-sm">
            <FileText className="w-4 h-4" /> Part PDF
          </a>
        )}
      </div>
    </div>
  )
}
