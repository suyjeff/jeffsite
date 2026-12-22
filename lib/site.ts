/**
 * The site's copy, links and structure in one place. Pages render this; to change what the site says, edit here
 * (writing pieces live in writing/*.md).
 */

export const LAST_UPDATED = 'Last updated December 2026'

export type RowData = {
  primary: string
  secondary?: string
  value?: string
  href?: string
  /** Link only the primary half ("Datadog", not ", Product Designer"). */
  linkPrimary?: boolean
  /** Kept here but not shown for now. */
  hidden?: boolean
}

export const footerLinks = [
  { label: 'About', href: '/about' },
  { label: 'Projects', href: '/projects' },
  { label: 'Thoughts', href: '/thoughts' },
] as const

/** Where the hash nav's back arrow goes: one level up. Home has no parent. */
export function parentOf(pathname: string): string | null {
  if (pathname === '/') return null
  if (pathname.startsWith('/writing/') || pathname.startsWith('/clippings/')) return '/thoughts'
  return '/'
}

export const home = {
  title: 'Jeffrey Su',
  intro:
    'Currently, I’m a product designer at Datadog, where I focus on designing and implementing scalable patterns for Datadog’s 1000+ integrations.',
  work: [
    { primary: 'Datadog', secondary: 'Product Designer', value: '2025 - Present', href: 'https://www.datadoghq.com', linkPrimary: true },
    { primary: 'MongoDB', secondary: 'Product Designer', value: '2022 - 2025', href: 'https://mongodb.com', linkPrimary: true },
    { primary: 'Andalusia Labs', secondary: 'Product Designer', value: '2022' },
    { primary: 'MongoDB', secondary: 'Product Design Intern', value: '2021', href: 'https://mongodb.com', linkPrimary: true },
    { primary: 'Salesforce', secondary: 'UX Design Intern', value: '2021', href: 'https://www.salesforce.com', linkPrimary: true },
  ] satisfies RowData[],
}

export const about = {
  title: 'About',
  intro: [
    'I grew up in Springfield, MO and now live in New York, NY.',
    'I’ve always loved beautiful interfaces and products. As a result, I’m deeply interested in all of the small visual details that contribute to a well-crafted product.',
    'Otherwise, I love to cook with friends, play basketball, hunt on eBay, and obsess over the NBA.',
  ],
  education: [
    { primary: 'Washington University in St. Louis', secondary: 'CS, Math, and Design', value: '2018 - 2022' },
  ] satisfies RowData[],
  /** The Resumé row isn't here: it opens the paper page (components/resume/ResumeLink) and sits third. */
  links: {
    x: { primary: 'X', secondary: '@suuujeff', href: 'https://x.com/suuujeff' },
    linkedin: { primary: 'LinkedIn', href: 'https://www.linkedin.com/in/su-jeff/' },
    github: { primary: 'GitHub', secondary: 'suyjeff', href: 'https://github.com/suyjeff' },
    email: { primary: 'Email', secondary: 'jeffyusu@gmail.com', href: 'mailto:jeffyusu@gmail.com' },
  } satisfies Record<string, RowData>,
  colophon: [
    { primary: 'Typescript' },
    { primary: 'Figma' },
    { primary: 'Claude Code', secondary: 'Desktop' },
    { primary: 'Grok Build' },
  ] satisfies RowData[],
}

export const projects = {
  title: 'Projects',
  intro: 'A few side projects that I’ve built in my free time in order to stay sharp and have a little fun.',
  web: [
    // Not built yet, so not a link.
    { primary: 'DRAYMOND [WIP]', secondary: 'NBA model', value: 'Present', hidden: true },
    { primary: 'CeeEmCee', secondary: 'Fantasy Football tool', value: 'Present', href: 'https://ff.sujeff.com' },
  ] satisfies RowData[],
}

export type ClippingSet = 'ralph-lauren' | 'basketball'

export const thoughts = {
  title: 'Thoughts',
  intro: 'A collection of writings, old case studies, and things that I find aesthetically interesting.',
  clippings: [
    { set: 'ralph-lauren', title: 'Ralph Lauren clippings' },
    { set: 'basketball', title: 'Basketball clippings' },
  ] as { set: ClippingSet; title: string; hidden?: boolean }[],
  caseStudies: [
    {
      primary: 'Custom Roles',
      secondary: 'MongoDB',
      value: '2025',
      href: 'https://www.figma.com/proto/TYr8ADxHB3LtvKdrt7RWW8?node-id=37-11813&locale=en',
    },
    {
      primary: 'Atlas SQL Schemas',
      secondary: 'MongoDB',
      value: '2025',
      href: 'https://www.figma.com/proto/TYr8ADxHB3LtvKdrt7RWW8?node-id=1-32831&locale=en',
    },
  ] satisfies RowData[],
  links: [
    {
      primary: 'thefastestdictionary.com',
      secondary: 'a super fast dictionary',
      value: '2026',
      href: 'https://thefastestdictionary.com',
    },
  ] satisfies RowData[],
}

export const clippingTitle = (set: ClippingSet) => thoughts.clippings.find((c) => c.set === set)!.title

/** The paragraphs under a clipping page's title. The pictures themselves are in content/clippings/. */
export const clippingIntro: Record<ClippingSet, string[]> = {
  'ralph-lauren': [
    'I don’t think it’s possible to be interested in clothes and not love Ralph Lauren. Rarely do my friends visit the Polo stores or talk about their latest offerings, yet the little pony shows up in all of their wardrobes. More than any other brand, Ralph Lauren embodies American style. Perhaps it’s due to their deep ties to the roots of modern American fashion. Maybe it’s their extensive catalog, which effortlessly dresses folks in the Wild West, Ivy League universities, ski resorts, and your average city block. For me, it was through the vast repository of old Ralph Lauren advertisements—think the Big Shirt, Polo Bear, and Tyson Beckford—that I found a deep love of their classic chinos and Oxford button-downs.',
    'Whatever it is, everybody wears Ralph Lauren. This is a collection of my favorite clippings from the brand that I’ve found across the web.',
  ],
  basketball: [
    'For how young it is, NBA internet culture has always surprised me with its deep archive of memes, clips, and reaction GIFs. The league’s legends have always shaped the broader culture, but no other sport turns its players’ candid moments into lasting internet canon the way basketball does.',
    'This is a collection of my favorite clippings from the NBA.',
  ],
}
