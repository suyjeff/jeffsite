import React from 'react'
import Forward from '../../components/site/Forward'
import { thoughts } from '../../lib/site'

// The writing index became part of Thoughts.
export default function WritingMoved() {
  return <Forward to="/thoughts" title={thoughts.title} label={thoughts.title} />
}
