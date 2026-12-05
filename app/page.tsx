import styles from "./page.module.css"

const appStoreUrl = process.env.APP_APPLE_ID
  ? `https://apps.apple.com/app/id${process.env.APP_APPLE_ID}`
  : "https://apps.apple.com/"

export default function Home() {
  return (
    <main className={styles.page}>
      <header className={styles.header}>
        <a className={styles.brand} href="#top" aria-label="Live Photo AI home">
          <LogoMark />
          <span>Live Photo AI</span>
        </a>

        <span className={styles.availability}>Made for iPhone</span>
      </header>

      <section className={styles.hero} id="top">
        <div className={styles.copy}>
          <p className={styles.eyebrow}>Give the moment a little more time.</p>
          <h1>
            Your photos,
            <br />
            now <em>alive.</em>
          </h1>
          <p className={styles.intro}>
            Turn any photo into a beautifully animated Live Photo with AI.
          </p>

          <a
            className={styles.storeLink}
            href={appStoreUrl}
            rel="noreferrer"
            target="_blank"
          >
            <AppStoreMark />
            <span>
              <small>Download on the</small>
              App Store
            </span>
          </a>
        </div>

        <div className={styles.artwork} aria-hidden="true">
          <div className={styles.orbit} />
          <figure className={styles.photo}>
            <svg viewBox="0 0 680 820" role="presentation">
              <rect width="680" height="820" fill="#d9d7f7" />
              <path
                d="M0 445 172 300l119 101 104-67 285 219v267H0Z"
                fill="#4e496a"
              />
              <path
                d="M0 490 188 363l101 87 121-77 270 199v248H0Z"
                fill="#2d293c"
              />
              <circle cx="506" cy="195" r="91" fill="#f7ce78" />
              <path
                d="M0 497c151-26 245 50 388 25 123-22 193 2 292 50v248H0Z"
                fill="#817dbd"
              />
              <g
                className={styles.waveBack}
                fill="none"
                stroke="#c2bff0"
                strokeWidth="15"
              >
                <path d="M-32 598c78-35 145 29 223-6s145 29 223-6 145 29 223-6 145 29 223-6" />
                <path d="M-99 696c78-35 145 29 223-6s145 29 223-6 145 29 223-6 145 29 223-6" />
              </g>
              <g
                className={styles.waveFront}
                fill="none"
                stroke="#eeeaf8"
                strokeWidth="19"
              >
                <path d="M-87 646c78-35 145 29 223-6s145 29 223-6 145 29 223-6 145 29 223-6" />
                <path d="M-42 757c78-35 145 29 223-6s145 29 223-6 145 29 223-6 145 29 223-6" />
              </g>
              <g
                className={styles.birds}
                fill="none"
                stroke="#2d293c"
                strokeLinecap="round"
                strokeWidth="9"
              >
                <path d="M125 170c18-17 36-17 54 0 18-17 36-17 54 0" />
                <path d="M245 225c13-12 26-12 39 0 13-12 26-12 39 0" />
              </g>
              <rect width="680" height="820" fill="url(#grain)" opacity=".12" />
              <defs>
                <filter id="noise">
                  <feTurbulence
                    baseFrequency=".72"
                    numOctaves="3"
                    seed="8"
                    stitchTiles="stitch"
                    type="fractalNoise"
                  />
                </filter>
                <pattern id="grain" width="100%" height="100%">
                  <rect
                    width="100%"
                    height="100%"
                    filter="url(#noise)"
                    opacity=".55"
                  />
                </pattern>
              </defs>
            </svg>

            <figcaption>
              <span>Summer, still moving</span>
              <LivePhotoMark />
            </figcaption>
          </figure>
          <span className={styles.motionNote}>AI motion · real Live Photo</span>
        </div>
      </section>

      <footer className={styles.footer}>
        <p>Make the photo you keep coming back to.</p>
        <nav aria-label="Legal and support">
          <a href="mailto:zachsents@gmail.com">Support</a>
          <a href="/privacy">Privacy</a>
          <a href="/terms">Terms</a>
        </nav>
      </footer>
    </main>
  )
}

function LogoMark() {
  return (
    <svg className={styles.logoMark} viewBox="0 0 40 40" aria-hidden="true">
      <rect width="40" height="40" rx="11" fill="currentColor" />
      <path
        d="M9.5 25.5 15.6 19l4.2 4 3.6-3.4 7.1 6.7"
        fill="none"
        stroke="#f6f1e7"
        strokeLinecap="round"
        strokeLinejoin="round"
        strokeWidth="2.8"
      />
      <circle cx="14.3" cy="14.5" r="2.2" fill="#f6f1e7" />
      <path
        d="M17 31c2 0 2.6-2 4.6-2s2.7 2 4.7 2 2.7-2 4.7-2"
        fill="none"
        stroke="#aaa7e8"
        strokeLinecap="round"
        strokeWidth="2.7"
      />
    </svg>
  )
}

function AppStoreMark() {
  return (
    <svg className={styles.storeMark} viewBox="0 0 28 28" aria-hidden="true">
      <path
        d="m9 21 6.6-11.7M12.5 6.7 22 23M5 18h18"
        fill="none"
        stroke="currentColor"
        strokeLinecap="round"
        strokeWidth="2.4"
      />
    </svg>
  )
}

function LivePhotoMark() {
  return (
    <svg
      className={styles.livePhotoMark}
      viewBox="0 0 30 30"
      aria-hidden="true"
    >
      <circle cx="15" cy="15" r="3" fill="currentColor" />
      <circle
        cx="15"
        cy="15"
        r="7"
        fill="none"
        stroke="currentColor"
        strokeDasharray="2.2 3"
        strokeLinecap="round"
        strokeWidth="1.8"
      />
      <circle
        cx="15"
        cy="15"
        r="11"
        fill="none"
        stroke="currentColor"
        strokeDasharray="3 4.5"
        strokeLinecap="round"
        strokeWidth="1.5"
      />
    </svg>
  )
}
