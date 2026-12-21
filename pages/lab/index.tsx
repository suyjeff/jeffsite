import React from 'react'
import Forward from '../../components/site/Forward'
import { projects } from '../../lib/site'

// Labs became Projects.
export default function LabMoved() {
  return <Forward to="/projects" title={projects.title} label={projects.title} />
}
