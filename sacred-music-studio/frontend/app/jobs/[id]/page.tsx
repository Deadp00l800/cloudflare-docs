"use client"

import { useEffect, useState, useCallback } from "react"
import { useParams } from "next/navigation"
import Link from "next/link"
import { ArrowLeft, Download, BookOpen } from "lucide-react"
import ProcessingStatus from "@/components/ProcessingStatus"
import StemPlayer from "@/components/StemPlayer"
import SheetMusicViewer from "@/components/SheetMusicViewer"

const API = process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:8000"

interface Stem {
  stem_key: string
  label: string
  audio_url: string
  midi_url?: string
  musicxml_url?: string
  pdf_url?: string
}

interface JobData {
  id: string
  status: string
  progress: number
  status_message: string
  stems: Stem[]
  full_score_pdf_url?: string
  error?: string
}

const POLL_MS = 4000

export default function JobPage() {
  const { id } = useParams<{ id: string }>()
  const [job, setJob] = useState<JobData | null>(null)
  const [view, setView] = useState<"stems" | "score">("stems")

  const poll = useCallback(async () => {
    try {
      const res = await fetch(`${API}/api/v1/jobs/${id}`)
      if (!res.ok) return
      const data: JobData = await res.json()
      setJob(data)
    } catch {
      // silently retry
    }
  }, [id])

  useEffect(() => {
    poll()
    const interval = setInterval(() => {
      setJob(prev => {
        if (prev?.status === "complete" || prev?.status === "failed") {
          clearInterval(interval)
        }
        return prev
      })
      poll()
    }, POLL_MS)
    return () => clearInterval(interval)
  }, [poll])

  const done = job?.status === "complete"
  const failed = job?.status === "failed"

  return (
    <div className="space-y-6">
      <div className="flex items-center gap-3">
        <Link href="/" className="btn-secondary px-3 py-2">
          <ArrowLeft className="w-4 h-4" />
        </Link>
        <h1 className="font-serif text-2xl font-bold text-sacred-800">Processing Score</h1>
      </div>

      {job ? (
        <>
          {/* Status */}
          <ProcessingStatus
            status={job.status}
            progress={job.progress}
            statusMessage={job.status_message}
          />

          {/* Results */}
          {done && (
            <>
              {/* View toggle */}
              <div className="flex gap-2 border-b border-parchment-200 pb-1">
                <button
                  onClick={() => setView("stems")}
                  className={`font-sans font-medium px-4 py-2 text-sm rounded-t-lg transition-colors ${
                    view === "stems"
                      ? "bg-sacred-600 text-white"
                      : "text-gray-500 hover:text-gray-800"
                  }`}
                >
                  Orchestral Stems
                </button>
                <button
                  onClick={() => setView("score")}
                  className={`font-sans font-medium px-4 py-2 text-sm rounded-t-lg transition-colors ${
                    view === "score"
                      ? "bg-sacred-600 text-white"
                      : "text-gray-500 hover:text-gray-800"
                  }`}
                >
                  Sheet Music
                </button>
              </div>

              {/* Full score download */}
              {job.full_score_pdf_url && (
                <div className="card flex items-center justify-between gap-4">
                  <div>
                    <p className="font-serif font-semibold text-gray-800">Full Conductor's Score</p>
                    <p className="font-sans text-xs text-gray-400 mt-0.5">All parts combined — print-ready PDF</p>
                  </div>
                  <a
                    href={job.full_score_pdf_url}
                    target="_blank"
                    rel="noreferrer"
                    className="btn-primary flex-shrink-0"
                  >
                    <Download className="w-4 h-4" /> Download PDF
                  </a>
                </div>
              )}

              {view === "stems" && (
                <div className="space-y-4">
                  {job.stems.map((stem, i) => (
                    <StemPlayer key={stem.stem_key} stem={stem} index={i} />
                  ))}
                </div>
              )}

              {view === "score" && (
                <div className="space-y-6">
                  {job.stems
                    .filter(s => s.musicxml_url)
                    .map(stem => (
                      <SheetMusicViewer
                        key={stem.stem_key}
                        musicxmlUrl={stem.musicxml_url!}
                        label={stem.label}
                      />
                    ))}
                </div>
              )}
            </>
          )}

          {failed && (
            <div className="card bg-red-50 border-red-200">
              <p className="font-sans text-sm text-red-700">{job.error ?? "An unexpected error occurred."}</p>
              <Link href="/" className="btn-primary mt-4 inline-flex">Try again</Link>
            </div>
          )}
        </>
      ) : (
        <div className="card text-center py-16 text-gray-400 font-sans">Loading…</div>
      )}
    </div>
  )
}
