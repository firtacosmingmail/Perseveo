import Link from "next/link";

export default function Home() {
  return (
    <div className="shell">
      <main className="card grape">
        <div className="mascot" aria-hidden="true">🦉</div>
        <h1>Perseveo</h1>
        <p>
          Finish what matters: plan your goal, book time for it, focus, and keep
          the habits that serve it.
        </p>
        <div className="actions">
          <Link className="pill" href="/privacy">Privacy policy</Link>
          <Link className="pill quiet" href="/delete-account">Delete account</Link>
        </div>
        <div className="brand">Perseveo · VV Software</div>
      </main>
    </div>
  );
}
