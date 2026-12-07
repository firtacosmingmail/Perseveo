import type { Metadata } from "next";
import { DeleteCallback } from "@/components/DeleteCallback";

export const metadata: Metadata = {
  title: "Delete your account",
  robots: { index: false, follow: false },
};

export default function DeleteAccountCallbackPage() {
  return (
    <div className="shell">
      <DeleteCallback />
    </div>
  );
}
