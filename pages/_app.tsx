import "../styles/globals.css";
import "../styles/fonts.css";
import "../styles/tokens.css";
import "../styles/site.css";
import "../styles/hashnav.css";
import "../styles/hashnav-skins.css";
import "../styles/toolbox.css";
import "../styles/toolbox-skins.css";
import "../styles/clippings.css";
import "@fontsource/ibm-plex-sans/400.css";
import "@fontsource/ibm-plex-sans/500.css";
import "@fontsource/ibm-plex-sans/600.css";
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
