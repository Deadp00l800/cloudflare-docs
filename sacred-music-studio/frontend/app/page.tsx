"use client"

import { useState, useRef } from "react"
import { useRouter } from "next/navigation"
import { Upload, Music, FileAudio, Loader2 } from "lucide-react"

const API = process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:8000"

const ACCEPTED = ".wav,.flac,.aiff,.mp3,.m4a,.ogg"
const SECTIONS = [
  { icon: "🎼", label: "Stem Separation", desc: "Choir, strings, brass, winds, bass, percussion isolated" },
  { icon: "🎵", label: "MIDI Transcription", desc: "Each section converted to precise MIDI notation" },
  { icon: "📄", label: "Sheet Music", desc: "Print-quality PDF score + individual parts via LilyPond" },
]

export default function HomePage() {
  const router = useRouter()
  const inputRef = useRef<HTMLInputElement>(null)
  const [file, setFile] = useState<File | null>(null)
  const [latinText, setLatinText] = useState("")
  const [dragging, setDragging] = useState(false)
  const [uploading, setUploading] = useState(false)
  const [error, setError] = useState("")

  function handleDrop(e: React.DragEvent) {
    e.preventDefault()
    setDragging(false)
    const f = e.dataTransfer.files[0]
    if (f) setFile(f)
  }

  async function handleSubmit() {
    if (!file) return
    setUploading(true)
    setError("")

    const form = new FormData()
    form.append("audio", file)
    if (latinText.trim()) form.append("latin_text", latinText.trim())

    try {
      const res = await fetch(`${API}/api/v1/jobs`, { method: "POST", body: form })
      if (!res.ok) {
        const err = await res.json().catch(() => ({}))
        throw new Error(err.detail ?? `Upload failed (${res.status})`)
      }
      const { job_id } = await res.json()
      router.push(`/jobs/${job_id}`)
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : "Upload failed")
      setUploading(false)
    }
  }

  return (
    <div className="space-y-8">
      {/* Hero */}
      <div className="text-center space-y-2 pt-4">
        <h1 className="text-3xl font-serif font-bold text-sacred-800">
          Sacred Choral Score Generator
        </h1>
        <p className="text-gray-500 font-sans text-sm max-w-lg mx-auto">
          Import your Latin choral recordings. We separate every orchestral section,
          transcribe each voice, and engrave print-ready sheet music for concert production.
        </p>
      </div>

      {/* Feature overview */}
      <div className="grid grid-cols-3 gap-4">
        {SECTIONS.map(s => (
          <div key={s.label} className="card text-center space-y-1 p-4">
            <div className="text-2xl">{s.icon}</div>
            <div className="font-sans font-semibold text-sm text-gray-800">{s.label}</div>
            <div className="font-sans text-xs text-gray-500">{s.desc}</div>
          </div>
        ))}
      </div>

      {/* Upload card */}
      <div className="card space-y-6">
        <h2 className="font-serif text-xl font-semibold text-sacred-700">Import Recording</h2>

        {/* Drop zone */}
        <div
          role="button"
          tabIndex={0}
          onClick={() => inputRef.current?.click()}
          onKeyDown={e => e.key === "Enter" && inputRef.current?.click()}
          onDragOver={e => { e.preventDefault(); setDragging(true) }}
          onDragLeave={() => setDragging(false)}
          onDrop={handleDrop}
          className={`
            border-2 border-dashed rounded-2xl p-10 text-center cursor-pointer transition-colors
            ${dragging ? "border-sacred-400 bg-sacred-50" : "border-parchment-300 hover:border-sacred-300 hover:bg-parchment-50"}
          `}
        >
          <input
            ref={inputRef}
            type="file"
            accept={ACCEPTED}
            className="hidden"
            onChange={e => e.target.files?.[0] && setFile(e.target.files[0])}
          />
          {file ? (
            <div className="flex flex-col items-center gap-2">
              <FileAudio className="w-10 h-10 text-sacred-500" />
              <span className="font-sans font-medium text-gray-800">{file.name}</span>
              <span className="font-sans text-xs text-gray-400">
                {(file.size / 1024 / 1024).toFixed(1)} MB
              </span>
            </div>
          ) : (
            <div className="flex flex-col items-center gap-3 text-gray-400">
              <Upload className="w-10 h-10" />
              <div>
                <p className="font-sans font-medium text-gray-600">Tap to select audio file</p>
                <p className="font-sans text-xs mt-1">WAV · FLAC · AIFF · MP3 · M4A — up to 500 MB</p>
              </div>
            </div>
          )}
        </div>

        {/* Latin text */}
        <div className="space-y-2">
          <label className="font-sans text-sm font-medium text-gray-700">
            Latin Text (optional but recommended)
          </label>
          <p className="font-sans text-xs text-gray-400">
            Paste the Latin lyrics so they can be embedded in the vocal score. Syllables are auto-aligned to notes.
          </p>
          <textarea
            value={latinText}
            onChange={e => setLatinText(e.target.value)}
            placeholder="Kyrie eleison, Christe eleison…"
            rows={4}
            className="w-full rounded-xl border border-parchment-300 px-4 py-3 font-sans text-sm
                       focus:outline-none focus:ring-2 focus:ring-sacred-400 resize-none"
          />
        </div>

        {error && (
          <p className="font-sans text-sm text-red-600 bg-red-50 rounded-xl px-4 py-3">{error}</p>
        )}

        <button
          onClick={handleSubmit}
          disabled={!file || uploading}
          className="btn-primary w-full text-base py-4"
        >
          {uploading ? (
            <><Loader2 className="w-5 h-5 animate-spin" /> Uploading…</>
          ) : (
            <><Music className="w-5 h-5" /> Analyze & Generate Score</>
          )}
        </button>
      </div>

      {/* Disclaimer */}
      <p className="font-sans text-xs text-center text-gray-400 max-w-md mx-auto">
        Dense orchestral transcription is an active AI research area. Generated scores
        serve as an accurate starting point — review in MuseScore or Sibelius before final print.
      </p>
    </div>
  )
}
