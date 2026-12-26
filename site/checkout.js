// PhotoForge — checkout page.
//
// This page takes no card details and sends nothing. The form only checks
// that the email looks right. No data is stored or transmitted.

const PLANS = {
  bundle: {
    name: "PhotoForge Bundle",
    meta: "LightCraft 0.23.0 + PhotoCraft 0.24.6 · 1 Mac",
    price: 99,
    icons: ["assets/lightcraft.png", "assets/photocraft.png"],
    includes: [
      "LightCraft 0.23.0 and PhotoCraft 0.24.6",
      "One installer, one license code",
      "Universal: Apple silicon and Intel",
      "Works offline · no subscription",
    ],
  },
  lightcraft: {
    name: "LightCraft",
    meta: "RAW photo editor and library · 1 Mac",
    price: 49,
    icons: ["assets/lightcraft.png"],
    includes: [
      "LightCraft 0.23.0 for macOS",
      "Universal: Apple silicon and Intel",
      "Works offline · no subscription",
    ],
  },
  photocraft: {
    name: "PhotoCraft",
    meta: "Layered image editor with real PSD files · 1 Mac",
    price: 69,
    icons: ["assets/photocraft.png"],
    includes: [
      "PhotoCraft 0.24.6 for macOS",
      "Universal: Apple silicon and Intel",
      "Works offline · no subscription",
    ],
  },
};

(function () {
  const params = new URLSearchParams(window.location.search);
  const plan = PLANS[params.get("plan")] || PLANS.bundle;
  const priceText = "$" + plan.price;

  // Order summary
  const icons = document.getElementById("summary-icons");
  plan.icons.forEach(function (src) {
    const img = document.createElement("img");
    img.src = src;
    img.width = 44;
    img.height = 44;
    img.alt = "";
    icons.append(img);
  });
  document.getElementById("summary-name").textContent = plan.name;
  document.getElementById("summary-meta").textContent = plan.meta;
  document.getElementById("summary-subtotal").textContent = priceText + ".00";
  document.getElementById("summary-total").textContent = priceText + ".00";
  const list = document.getElementById("summary-list");
  plan.includes.forEach(function (line) {
    const li = document.createElement("li");
    li.textContent = line;
    list.append(li);
  });

  const form = document.getElementById("pay-form");
  const payBtn = document.getElementById("pay-btn");
  const email = document.getElementById("email");
  const error = document.getElementById("pay-error");
  const grid = document.getElementById("checkout-grid");
  const done = document.getElementById("checkout-done");
  payBtn.textContent = "Pay " + priceText;

  email.addEventListener("input", function () {
    error.hidden = true;
  });

  form.addEventListener("submit", function (event) {
    event.preventDefault();
    if (!/^\S+@\S+\.\S+$/.test(email.value.trim())) {
      error.hidden = false;
      email.focus();
      return;
    }
    error.hidden = true;
    form.reset();
    grid.hidden = true;
    done.hidden = false;
    document.getElementById("done-plan").textContent =
      "To get a license code for " + plan.name + ", contact the person who gave you this link.";
    window.scrollTo({ top: 0, behavior: "smooth" });
  });
})();
