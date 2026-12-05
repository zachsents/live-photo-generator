import styles from "../legal.module.css"

export default function TermsOfUse() {
  return (
    <main className={styles.page}>
      <a className={styles.back} href="/">
        ← Live Photo AI
      </a>
      <h1>Terms of Use</h1>
      <p className={styles.muted}>Effective August 4, 2026</p>

      <h2>Eligibility and permission</h2>
      <p>
        You must be at least 18 years old to use Live Photo AI. You may submit
        only photos and other content that you own or have permission to use,
        including permission from identifiable people where required. You grant
        us the limited permission necessary to process that content and return
        your generated result.
      </p>

      <h2>Acceptable use</h2>
      <p>You may not use Live Photo AI to create or facilitate:</p>
      <ul>
        <li>
          Illegal activity or infringement of privacy or intellectual-property
          rights.
        </li>
        <li>Child exploitation or non-consensual intimate imagery.</li>
        <li>
          Sexually explicit, hateful, harassing, violent, or harmful content.
        </li>
        <li>
          Fraud, scams, or deceptive impersonation of a living or dead person.
        </li>
        <li>
          Misleading claims that AI-generated media was created solely by a
          human.
        </li>
        <li>
          Attempts to bypass safety filters or interfere with the service.
        </li>
      </ul>
      <p>
        Requests may be blocked, and access may be suspended, when needed to
        enforce these rules or our providers&apos; policies.
      </p>

      <h2>AI-generated results</h2>
      <p>
        Results may be inaccurate, unexpected, or similar to content generated
        for others. Review a result before sharing it and clearly disclose its
        AI-generated nature when needed to avoid deception or comply with law.
        You are responsible for how you use and share inputs and outputs.
      </p>

      <h2>Purchases and credits</h2>
      <p>
        Purchases are processed by Apple as consumable in-app purchases. The
        current pack provides three generation credits and one motion redo.
        Purchased credits do not expire. A failed server generation is refunded
        to the in-app balance automatically. App Store refunds are handled by
        Apple under Apple&apos;s applicable terms and policies.
      </p>

      <h2>Service availability</h2>
      <p>
        AI generation depends on third-party services and may occasionally be
        delayed, filtered, or unavailable. We may update or discontinue the
        service, subject to obligations that apply to unused purchased credits.
        Live Photo AI is provided without a guarantee that every generation will
        meet your expectations.
      </p>

      <h2>Contact</h2>
      <p>
        Questions: <a href="mailto:zachsents@gmail.com">zachsents@gmail.com</a>
      </p>
    </main>
  )
}
