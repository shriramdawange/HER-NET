import Link from "next/link";
import { signOut } from "@/app/login/actions";

export default function UnauthorizedPage() {
  return (
    <main className="unauthorized-page">
      <div className="unauthorized-card">
        <div className="brand-mark">H</div>
        <span className="eyebrow">ACCESS NOT PROVISIONED</span>
        <h1>This account is not authorised.</h1>
        <p>Your account has no active HER-NET police or super-admin membership. Ask the system owner to provision access.</p>
        <div className="unauthorized-actions">
          <Link className="button button-secondary" href="/login">Back to sign in</Link>
          <form action={signOut}><button className="button button-primary" type="submit">Sign out</button></form>
        </div>
      </div>
    </main>
  );
}
