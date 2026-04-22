"use client"

import { useEffect, useRef, useState } from "react"
import { ZoomIn, ZoomOut, Printer } from "lucide-react"

interface Props {
  musicxmlUrl: string
  label: string
}

export default function SheetMusicViewer({ musicxmlUrl, label }: Props) {
  const containerRef = useRef<HTMLDivElement>(null)
  const [zoom, setZoom] = useState(1.0)
  const [error, setError] = useState("")
  const [loaded, setLoaded] = useState(false)
  const osmdRef = useRef<unknown>(null)

  useEffect(() => {
    let cancelled = false

    async function loadOSMD() {
      try {
        // Dynamically import OSMD to avoid SSR issues
        const { OpenSheetMusicDisplay } = await import("opensheetmusicdisplay")
        if (cancelled || !containerRef.current) return

        const osmd = new OpenSheetMusicDisplay(containerRef.current, {
          autoResize: true,
          drawTitle: true,
          drawComposer: false,
          drawLyricist: false,
          drawingParameters: "default",
          renderSingleHorizontalStaffline: false,
        })
        osmdRef.current = osmd

        const xmlRes = await fetch(musicxmlUrl)
        if (!xmlRes.ok) throw new Error("Failed to load MusicXML")
        const xml = await xmlRes.text()

        await osmd.load(xml)
        osmd.render()
        if (!cancelled) setLoaded(true)
      } catch (e: unknown) {
        if (!cancelled) setError(e instanceof Error ? e.message : "Failed to render score")
      }
    }

    loadOSMD()
    return () => { cancelled = true }
  }, [musicxmlUrl])

  function adjustZoom(delta: number) {
    setZoom(z => {
      const next = Math.max(0.5, Math.min(2.0, z + delta))
      if (containerRef.current) {
        containerRef.current.style.transform = `scale(${next})`
        containerRef.current.style.transformOrigin = "top left"
      }
      return next
    })
  }

  function print() {
    window.print()
  }

  return (
    <div className="card space-y-3">
      <div className="flex items-center justify-between">
        <h3 className="font-serif text-lg font-semibold text-sacred-700">{label}</h3>
        <div className="flex items-center gap-2">
          <button onClick={() => adjustZoom(-0.1)} className="btn-secondary px-3 py-2">
            <ZoomOut className="w-4 h-4" />
          </button>
          <span className="font-sans text-sm text-gray-500 w-12 text-center">{Math.round(zoom * 100)}%</span>
          <button onClick={() => adjustZoom(0.1)} className="btn-secondary px-3 py-2">
            <ZoomIn className="w-4 h-4" />
          </button>
          <button onClick={print} className="btn-secondary px-3 py-2">
            <Printer className="w-4 h-4" />
          </button>
        </div>
      </div>

      {error && (
        <p className="font-sans text-sm text-red-600 bg-red-50 rounded-xl px-4 py-3">{error}</p>
      )}

      {!loaded && !error && (
        <div className="h-64 flex items-center justify-center text-gray-400 font-sans text-sm">
          Loading notation…
        </div>
      )}

      <div className="overflow-auto border border-parchment-200 rounded-xl bg-white p-4 print:border-0">
        <div ref={containerRef} className="min-h-64" />
      </div>
    </div>
  )
}
