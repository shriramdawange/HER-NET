'use client';

import { useState } from "react";
import Link from "next/link";
import Image from "next/image";
import { usePathname } from "next/navigation";
import { signOut } from "@/app/login/actions";

type Props = {
  email: string;
  role: string;
  stationId: string | null;
  children: React.ReactNode;
};

const navigation = [
  { href: "/dashboard", label: "Command centre", icon: "⌂", roles: ["super_admin", "police_admin", "police_officer"] },
  { href: "/dashboard/incidents", label: "Incident desk", icon: "◉", roles: ["super_admin", "police_admin", "police_officer"] },
  { href: "/dashboard/users", label: "User access", icon: "♙", roles: ["super_admin"] },
  { href: "/dashboard/responders", label: "Responder review", icon: "◇", roles: ["super_admin"] },
  { href: "/dashboard/stations", label: "Police stations", icon: "⌖", roles: ["super_admin"] },
  { href: "/dashboard/audit", label: "Audit trail", icon: "≡", roles: ["super_admin", "police_admin", "police_officer"] },
];

const roleLabel: Record<string,string> = {
  super_admin: "Super administrator",
  police_admin: "Police administrator",
  police_officer: "Station officer",
};

export function AdminShell({ email, role, stationId, children }: Props) {
  const pathname = usePathname();
  const [menuOpen,setMenuOpen] = useState(false);
  const visible = navigation.filter(item => item.roles.includes(role));
  const initials = email.slice(0,1).toUpperCase();

  return (
    <div className="app-frame">
      {menuOpen && <button className="sidebar-overlay" aria-label="Close navigation" onClick={() => setMenuOpen(false)} />}
      <aside className={"sidebar" + (menuOpen ? " open" : "")}>
        <div className="brand-lockup">
          <Image src="/hernet_logo.png" alt="HER-NET" width={38} height={38} className="brand-mark-image" priority />
          <div><div className="brand-name">HER-NET</div><div className="brand-subtitle">POLICE COMMAND CONSOLE</div></div>
        </div>
        <div className="sidebar-divider" />
        <div className="sidebar-label">OPERATIONS</div>
        <nav className="nav-list">
          {visible.map(item => {
            const active = pathname === item.href || (item.href !== "/dashboard" && pathname.startsWith(item.href + "/"));
            return (
              <Link key={item.href} href={item.href} className={"nav-link" + (active ? " active" : "")} onClick={() => setMenuOpen(false)}>
                <span className="nav-symbol">{item.icon}</span><span>{item.label}</span>
              </Link>
            );
          })}
        </nav>
        <div className="sidebar-bottom">
          <div className="secure-card">
            <strong><span className="secure-dot" />Restricted workspace</strong>
            <p>Access is scoped by your active station membership and database permissions.</p>
          </div>
        </div>
      </aside>
      <div className="shell-main">
        <header className="topbar">
          <div className="topbar-left">
            <button className="mobile-menu-button" aria-label="Open navigation" onClick={() => setMenuOpen(true)}>☰</button>
            <div><div className="topbar-title">HER-NET Operations</div><div className="topbar-subtitle">Live safety coordination · Restricted access</div></div>
          </div>
          <div className="topbar-right">
            <span className="live-pill"><span /> SECURE SESSION</span>
            <div className="topbar-divider" />
            <div className="operator-info"><div className="operator-email">{email}</div><div className="operator-role">{roleLabel[role] ?? role}{stationId ? " · Station scoped" : " · All stations"}</div></div>
            <div className="operator-avatar">{initials}</div>
            <form action={signOut}><button className="button button-secondary" type="submit">Sign out</button></form>
          </div>
        </header>
        <main className="main-content">{children}</main>
      </div>
    </div>
  );
}
