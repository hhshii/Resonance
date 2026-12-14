import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { BrowserRouter } from "react-router";
import { detectInitialLocale, loadLocale } from "@/lib/i18n";
import App from "./App";
import "./index.css";

const initialLocale = detectInitialLocale();
loadLocale(initialLocale).then((initialStrings) => {
  createRoot(document.getElementById("root")!).render(
    <StrictMode>
      <BrowserRouter>
        <App initialLocale={initialLocale} initialStrings={initialStrings} />
      </BrowserRouter>
    </StrictMode>,
  );
});
