const prototypeUrl = "https://www.figma.com/design/oRlEWtG9ijU2ZWOL14ICmf/HER-NET-Mobile-App-Redesign?node-id=0-1";
const downloadUrl = "https://github.com/shriramdawange/HER-NET/releases/latest/download/HER-NET-android.apk";

function Mark({ light = false }: { light?: boolean }) {
  return (
    <span className={`hn-mark ${light ? "hn-mark-light" : ""}`} aria-hidden="true">
      <svg viewBox="0 0 40 40" role="img">
        <path d="M20 3.5 34 9v10.4c0 8.5-5.7 14.2-14 17.1C11.7 33.6 6 27.9 6 19.4V9L20 3.5Z" />
        <path d="m13.3 20.2 4.5 4.4 9.2-10" />
      </svg>
    </span>
  );
}

function Arrow() {
  return <span className="hn-arrow" aria-hidden="true">↗</span>;
}

function PinMap() {
  return (
    <svg className="hn-map-art" viewBox="0 0 520 300" role="img" aria-label="Illustrative map showing a route between two locations">
      <defs>
        <pattern id="map-grid" width="36" height="36" patternUnits="userSpaceOnUse">
          <path d="M36 0H0V36" fill="none" stroke="#d8e6e3" strokeWidth="1" />
        </pattern>
      </defs>
      <rect width="520" height="300" rx="22" fill="#edf5ef" />
      <rect width="520" height="300" rx="22" fill="url(#map-grid)" />
      <path d="M-18 74 535 18M-15 186 544 131M40 -12 100 314M245 -12 296 314M435 -12 479 314" stroke="#fff" strokeWidth="20" fill="none" />
      <path d="M-18 74 535 18M-15 186 544 131M40 -12 100 314M245 -12 296 314M435 -12 479 314" stroke="#c9d8d3" strokeWidth="1.3" fill="none" />
      <path d="M42 270c50-58 86-64 133-93 54-34 68-49 103-48 39 0 60-32 89-67 28-34 64-36 111-42" stroke="#fff" strokeWidth="14" fill="none" strokeLinecap="round" />
      <path d="M42 270c50-58 86-64 133-93 54-34 68-49 103-48 39 0 60-32 89-67 28-34 64-36 111-42" stroke="#2eaf9b" strokeWidth="4.5" strokeDasharray="7 9" fill="none" strokeLinecap="round" />
      <circle cx="42" cy="270" r="10" fill="#3267e8" stroke="#fff" strokeWidth="5" />
      <circle cx="478" cy="20" r="10" fill="#e84d64" stroke="#fff" strokeWidth="5" />
      <g transform="translate(276 127)">
        <circle r="19" fill="#3267e8" opacity=".12" />
        <circle r="8" fill="#3267e8" stroke="#fff" strokeWidth="4" />
      </g>
      <g transform="translate(115 202)">
        <rect x="-48" y="-43" width="96" height="25" rx="12.5" fill="#fff" stroke="#dce7e2" />
        <text x="0" y="-26" textAnchor="middle" fontSize="10" fill="#23443d" fontWeight="700">Approx. area</text>
      </g>
      <g transform="translate(387 66)">
        <rect x="-43" y="-42" width="86" height="25" rx="12.5" fill="#fff" stroke="#dce7e2" />
        <text x="0" y="-25" textAnchor="middle" fontSize="10" fill="#23443d" fontWeight="700">Help nearby</text>
      </g>
    </svg>
  );
}

export default function Home() {
  return (
    <main className="hn-landing">
      <div className="hn-announce">
        <span className="hn-announce-dot" />
        <span>PROTOTYPE IN TESTING</span>
        <span className="hn-announce-divider">·</span>
        <span>Hackathon preview and demo links</span>
      </div>

      <header className="hn-nav-wrap">
        <nav className="hn-nav hn-container" aria-label="Main navigation">
          <a href="/" className="hn-brand" aria-label="HER-NET home">
            <Mark />
            <span>
              <strong>HER-NET</strong>
              <small>PEOPLE AROUND. SAFETY WITHIN.</small>
            </span>
          </a>
          <div className="hn-nav-links">
            <a href="#how-it-works">How it works</a>
            <a href="#platform">Platform</a>
            <a href="#pilot">Pilot status</a>
          </div>
          <a className="hn-nav-cta" href={downloadUrl}><span className="hn-download-icon">↓</span> Download app</a>
        </nav>
      </header>

      <section className="hn-hero hn-container">
        <div className="hn-hero-copy">
          <div className="hn-eyebrow"><span /> A CONNECTED SAFETY NETWORK</div>
          <h1>Safety works<br /><em>better together.</em></h1>
          <p className="hn-hero-lead">
            HER-NET connects women to the people they trust, consent-based community support,
            and a coordinated incident workspace — with privacy at the centre.
          </p>
          <div className="hn-hero-actions">
            <a className="hn-button hn-button-primary" href={prototypeUrl} target="_blank" rel="noreferrer">
              Explore mobile app design <Arrow />
            </a>
            <a className="hn-button hn-button-dark" href={downloadUrl}>
              <span className="hn-download-icon">↓</span> Download Android test build
            </a>
          </div>
          <div className="hn-hero-meta">
            <span><i className="hn-check">✓</i> Mobile UI design</span>
            <span><i className="hn-check">✓</i> Android testing build</span>
            <span><i className="hn-check">✓</i> Restricted operator portal</span>
          </div>
        </div>

        <div className="hn-hero-visual">
          <div className="hn-orbit hn-orbit-one" />
          <div className="hn-orbit hn-orbit-two" />
          <div className="hn-device">
            <div className="hn-device-top"><span>9:41</span><span>● ▮ ▰</span></div>
            <div className="hn-device-brand"><Mark /><span><b>HER-NET</b><small>YOUR SAFETY NETWORK</small></span><span className="hn-avatar">S</span></div>
            <div className="hn-device-greeting">Good afternoon</div>
            <div className="hn-device-title">Your safety, at a glance.</div>
            <div className="hn-ready"><span /> PROTECTION READY <small>DEMO PREVIEW</small></div>
            <div className="hn-device-map"><PinMap /><span className="hn-map-live">ILLUSTRATIVE MAP</span></div>
            <div className="hn-sos"><span className="hn-sos-symbol">SOS</span><span><b>HOLD TO SEND SOS</b><small>Hold for 3 seconds to start an alert</small></span><strong>›</strong></div>
            <div className="hn-device-tools">
              <span><i>◎</i><b>Safety Circle</b><small>People you trust</small></span>
              <span><i>⌖</i><b>Live map</b><small>Location view</small></span>
            </div>
            <div className="hn-device-foot"><span>⌂</span><span>♡</span><span>◉</span><span>▤</span><span>○</span></div>
          </div>
          <div className="hn-float-card hn-float-top"><span className="hn-float-icon">✦</span><span><b>Consent first</b><small>Location stays in her control</small></span></div>
          <div className="hn-float-card hn-float-bottom"><span className="hn-float-icon hn-float-green">✓</span><span><b>One coordinated view</b><small>People · responders · operators</small></span></div>
          <div className="hn-visual-note">Illustrative product preview · not a live incident</div>
        </div>
      </section>

      <section className="hn-proof-strip">
        <div className="hn-container hn-proof-inner">
          <span>DESIGNED AROUND FOUR PRINCIPLES</span>
          <b>Trusted people</b><i />
          <b>Consent-led sharing</b><i />
          <b>Verified response</b><i />
          <b>Accountable coordination</b>
        </div>
      </section>

      <section id="how-it-works" className="hn-section hn-container">
        <div className="hn-section-heading">
          <div>
            <div className="hn-eyebrow">A SIMPLE, CONNECTED FLOW</div>
            <h2>Support that moves<br /><em>with her choices.</em></h2>
          </div>
          <p>From the first alert to the incident record, each step is designed to keep the right people informed without removing control from the person asking for help.</p>
        </div>
        <div className="hn-steps">
          <article className="hn-step">
            <span className="hn-step-no">01</span><div className="hn-step-icon hn-blue">⌁</div>
            <h3>Raise an SOS</h3><p>A deliberate press-and-hold starts an emergency session and records the incident.</p>
          </article>
          <article className="hn-step">
            <span className="hn-step-no">02</span><div className="hn-step-icon hn-coral">♡</div>
            <h3>Alert trusted people</h3><p>Configured Safety Circle members can receive incident alerts through supported channels.</p>
          </article>
          <article className="hn-step">
            <span className="hn-step-no">03</span><div className="hn-step-icon hn-teal">⌖</div>
            <h3>Share by consent</h3><p>Precise location access is requested from the member and can be denied or revoked.</p>
          </article>
          <article className="hn-step">
            <span className="hn-step-no">04</span><div className="hn-step-icon hn-violet">▤</div>
            <h3>Coordinate responsibly</h3><p>Authorised operators get a structured view of incident activity and response status.</p>
          </article>
        </div>
      </section>

      <section id="platform" className="hn-platform-section">
        <div className="hn-container">
          <div className="hn-section-heading hn-section-heading-light">
            <div>
              <div className="hn-eyebrow">ONE NETWORK. CONNECTED EXPERIENCES.</div>
              <h2>Built for every<br /><em>part of the response.</em></h2>
            </div>
            <p>Three connected touchpoints bring the member experience, community response and authorised incident coordination into one prototype.</p>
          </div>
          <div className="hn-platform-grid">
            <article className="hn-platform-card">
              <div className="hn-platform-icon">▣</div><span className="hn-platform-label">01 · MOBILE APP</span>
              <h3>HER-NET for members</h3>
              <p>Safety Circle, SOS session, live map, location permissions, and incident history.</p>
              <a href={downloadUrl}>Download testing build <Arrow /></a>
            </article>
            <article className="hn-platform-card hn-platform-card-featured">
              <div className="hn-platform-icon">⌖</div><span className="hn-platform-label">02 · COMMUNITY</span>
              <h3>Consent-led response</h3>
              <p>Nearby verified responders can offer help. Precise location remains hidden until approved.</p>
              <a href={prototypeUrl} target="_blank" rel="noreferrer">Explore app screens <Arrow /></a>
            </article>
            <article className="hn-platform-card">
              <div className="hn-platform-icon">▤</div><span className="hn-platform-label">03 · OPERATIONS</span>
              <h3>Police operations console</h3>
              <p>A restricted workspace for authorised operators, station-scoped views and incident records.</p>
              <a href="/login">Open operator sign-in <Arrow /></a>
            </article>
          </div>
        </div>
      </section>

      <section id="pilot" className="hn-pilot-section hn-container">
        <div className="hn-pilot-copy">
          <div className="hn-eyebrow">HACKATHON DEMO · TESTING PHASE</div>
          <h2>Try the prototype.<br /><em>See what we’re building.</em></h2>
          <p>HER-NET is an active prototype. The app and workflows are being tested; this page gives reviewers one dependable place to open the design, access the current Android build and reach the restricted operations portal.</p>
          <div className="hn-pilot-actions">
            <a className="hn-button hn-button-primary" href={prototypeUrl} target="_blank" rel="noreferrer">Open mobile app design <Arrow /></a>
            <a className="hn-text-link" href="/login">Police console sign-in <Arrow /></a>
          </div>
        </div>
        <aside className="hn-pilot-status">
          <div className="hn-status-row"><span className="hn-status-dot" /><b>Prototype</b><span className="hn-status-tag">Interactive</span></div>
          <div className="hn-status-row"><span className="hn-status-dot" /><b>Android app</b><span className="hn-status-tag hn-status-testing">Testing build</span></div>
          <div className="hn-status-row"><span className="hn-status-dot" /><b>Police console</b><span className="hn-status-tag hn-status-restricted">Restricted access</span></div>
          <div className="hn-status-note"><b>Important</b><p>HER-NET is not an official government or police service and is not a substitute for emergency services. In India, call <strong>112</strong> when immediate assistance is needed. Do not rely on this testing build in a real emergency.</p></div>
        </aside>
      </section>

      <section className="hn-download-band">
        <div className="hn-container hn-download-inner">
          <div><span className="hn-download-kicker">ANDROID · TESTING BUILD</span><h2>Get the latest HER-NET app.</h2><p>Download the current Android prototype build. Installation may require allowing apps from this source.</p></div>
          <a className="hn-button hn-button-white" href={downloadUrl}>Download Android APK <span>↓</span></a>
        </div>
      </section>

      <footer className="hn-footer">
        <div className="hn-container hn-footer-main">
          <a href="/" className="hn-brand hn-brand-footer"><Mark light /><span><strong>HER-NET</strong><small>PEOPLE AROUND. SAFETY WITHIN.</small></span></a>
          <div className="hn-footer-links">
            <a href={prototypeUrl} target="_blank" rel="noreferrer">Figma app design</a>
            <a href="/login">Police operations</a>
            <a href={downloadUrl}>Android APK</a>
            <a href="https://github.com/shriramdawange/HER-NET" target="_blank" rel="noreferrer">GitHub</a>
          </div>
        </div>
        <div className="hn-container hn-footer-bottom">
          <span>© {new Date().getFullYear()} HER-NET · A GenSolutions prototype</span>
          <span>Independent pilot · Not an official government service</span>
        </div>
      </footer>
    </main>
  );
}
