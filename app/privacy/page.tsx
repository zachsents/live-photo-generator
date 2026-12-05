import styles from "../legal.module.css"

export default function PrivacyPolicy() {
  return (
    <main className={styles.page}>
      <a className={styles.back} href="/">
        ← Live Photo AI
      </a>
      <h1>Privacy Policy</h1>
      <p className={styles.muted}>Effective August 4, 2026</p>

      <p>
        Live Photo AI turns a photo you choose into an AI-generated Live Photo.
        This policy explains what is processed when you use the app. Live Photo
        AI is intended only for people age 18 or older.
      </p>

      <h2>Data we process</h2>
      <ul>
        <li>The photo you select and any image or motion prompts you enter.</li>
        <li>
          The generated still image and video needed to create your Live Photo.
        </li>
        <li>
          A random app identifier, App Store transaction information, credit
          balance, and generation debit/refund records used to provide purchases
          and prevent duplicate redemption.
        </li>
        <li>
          Technical request and error information needed to operate the service.
        </li>
      </ul>
      <p>
        We do not use advertising or third-party analytics, sell personal data,
        or track you across apps or websites.
      </p>

      <h2>How AI processing works</h2>
      <p>
        When you request a generation, your selected photo and prompts are sent
        to our service hosted by Vercel and then to Google&apos;s paid AI APIs.
        Google returns the generated media to our service so the app can
        download it and save the Live Photo on your device. Google states that
        paid API prompts and responses are not used to improve its models,
        although it may retain them for a limited period for safety, abuse
        prevention, and legal obligations.
      </p>

      <h2>Storage and retention</h2>
      <p>
        Purchase and credit records are retained while needed to provide your
        balance, prevent duplicate redemptions, handle refunds, and meet legal
        or accounting obligations. Generation inputs and outputs are processed
        in encrypted Vercel Workflow records and retained only as needed to
        deliver the result, troubleshoot failures, secure the service, and
        follow our providers&apos; retention processes. Generated video download
        links expire after 30 minutes. Temporary media downloaded by the app is
        removed after the Live Photo is saved.
      </p>

      <h2>Your choices</h2>
      <p>
        You choose each photo sent for processing. You can withdraw
        AI-processing consent from Privacy &amp; AI inside the app, which
        disables generation until you consent again. To request access to or
        deletion of associated service data, email us. Some transaction records
        may be retained where required for fraud prevention, refunds, tax,
        accounting, or legal compliance.
      </p>

      <h2>Service providers</h2>
      <ul>
        <li>Google processes image, prompt, and generated-media data.</li>
        <li>Vercel hosts the API and encrypted generation workflows.</li>
        <li>Neon hosts the purchase and credit database.</li>
        <li>
          Apple processes App Store purchases under Apple&apos;s privacy policy.
        </li>
      </ul>

      <h2>Contact</h2>
      <p>
        Questions or privacy requests:{" "}
        <a href="mailto:zachsents@gmail.com">zachsents@gmail.com</a>
      </p>
    </main>
  )
}
