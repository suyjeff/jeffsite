import React from 'react'
import { MDXRemote, MDXRemoteSerializeResult } from 'next-mdx-remote'
import { serialize } from 'next-mdx-remote/serialize'
import Layout from '../../components/site/Layout'
import TextLink from '../../components/site/TextLink'
import { pieceSlugs, readPiece } from '../../lib/writing'

type Props = {
  title: string
  year: string
  content: MDXRemoteSerializeResult
}

const components = {
  a: ({ href = '', children }: React.AnchorHTMLAttributes<HTMLAnchorElement>) => (
    <TextLink href={href}>{children}</TextLink>
  ),
}

export default function WritingPiecePage({ title, year, content }: Props) {
  return (
    <Layout title={title} aside={year} footer={false}>
      <div className="piece-body">
        <MDXRemote {...content} components={components} />
      </div>
    </Layout>
  )
}

export async function getStaticPaths() {
  return { paths: pieceSlugs().map((slug) => ({ params: { slug } })), fallback: false }
}

export async function getStaticProps({ params }: { params: { slug: string } }) {
  const { title, year, body } = readPiece(params.slug)
  const content = await serialize(body, { mdxOptions: { format: 'md' } })
  return { props: { title, year, content } }
}
