import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { signIn } from "./actions";

type Props = { searchParams: Promise<{ error?: string }> };

export default async function LoginPage({ searchParams }: Props) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (user) redirect("/dashboard");

  const params = await searchParams;
  const errorMessage = params.error === "invalid_credentials"
    ? "Email or password is incorrect."
    : params.error === "missing_fields"
      ? "Enter your email and password."
      : null;

  return (
    <main className="login-page">
      <section className="login-panel">
        <div className="brand-lockup">
          <div className="brand-mark">H</div>
          <div>
            <div className="brand-name">HER-NET</div>
            <div className="brand-subtitle">POLICE COMMAND CONSOLE</div>
          </div>
        </div>
        <div className="login-copy">
          <span className="eyebrow">RESTRICTED ACCESS</span>
          <h1>Incident coordination,<br /><em>with accountability.</em></h1>
          <p>Secure workspace for authorised police personnel and HER-NET system administrators.</p>
        </div>
        <form action={signIn} className="login-form">
          <label htmlFor="email">Official email</label>
          <input id="email" name="email" type="email" autoComplete="username" placeholder="name@department.gov.in" required />
          <label htmlFor="password">Password</label>
          <input id="password" name="password" type="password" autoComplete="current-password" placeholder="Your password" required />
          {errorMessage && <div className="form-error">{errorMessage}</div>}
          <button className="button button-primary button-full" type="submit">Sign in securely <span>→</span></button>
        </form>
        <div className="login-footnote">Access is provisioned by a HER-NET super-admin. Public registration is disabled.</div>
      </section>
      <aside className="login-aside">
        <div className="login-aside-glow" />
        <div className="login-aside-content">
          <div className="live-indicator"><span /> SECURE OPERATIONS ENVIRONMENT</div>
          <div className="login-quote">A faster view of the incident.<br />A clearer chain of responsibility.</div>
          <div className="login-aside-bottom">HER-NET <span>·</span> PEOPLE AROUND. SAFETY WITHIN.</div>
        </div>
      </aside>
    </main>
  );
}
