import "../styles/globals.css";
import "../styles/fonts.css";
import "../styles/tokens.css";
import "../styles/site.css";
import "../styles/hashnav.css";
import "../styles/hashnav-skins.css";
import "../styles/toolbox.css";
import "../styles/toolbox-skins.css";
import "../styles/clippings.css";
// Only the résumé viewer's invisible text layer uses it (styles/resume.css).
import "@fontsource/ibm-plex-sans/latin-400.css";
import "../styles/resume.css";
import type { AppProps } from "next/app";
import SiteShell from "../components/site/SiteShell";

function MyApp({ Component, pageProps }: AppProps) {
  return (
    <SiteShell>
      <Component {...pageProps} />
    </SiteShell>
  );
}

export default MyApp;
