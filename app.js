const products = [
  {
    id: "esp32",
    name: "ESP32 Dev Board",
    category: "microcontrollers",
    categoryLabel: "Microcontroller",
    price: 12.5,
    description: "A compact Wi-Fi + Bluetooth LE starting point for connected projects.",
    code: "ET / 001",
    badge: "Maker pick",
    tone: "sage",
    art: "ESP32",
    artClass: ""
  },
  {
    id: "pico",
    name: "Raspberry Pi Pico 2 W",
    category: "microcontrollers",
    categoryLabel: "Microcontroller",
    price: 8.5,
    description: "A small wireless microcontroller board for learning and prototyping.",
    code: "ET / 002",
    badge: "",
    tone: "sand",
    art: "PICO",
    artClass: ""
  },
  {
    id: "uno",
    name: "Arduino UNO R4 WiFi",
    category: "microcontrollers",
    categoryLabel: "Microcontroller",
    price: 27.5,
    description: "A familiar development board with wireless connectivity for new builds.",
    code: "ET / 003",
    badge: "",
    tone: "blue",
    art: "UNO",
    artClass: "art-uno"
  },
  {
    id: "pi5",
    name: "Raspberry Pi 5",
    category: "single-board computers",
    categoryLabel: "Single-board computer",
    price: 60,
    description: "A capable single-board computer for desktop, server, and maker projects.",
    code: "ET / 004",
    badge: "Build favorite",
    tone: "sage",
    art: "PI 5",
    artClass: "art-pi"
  },
  {
    id: "flipper",
    name: "Flipper Zero",
    category: "security lab",
    categoryLabel: "Security lab",
    price: 169,
    description: "A portable multi-tool for learning about devices you own and authorized lab systems.",
    code: "ET / 005",
    badge: "",
    tone: "sand",
    art: "LAB",
    artClass: "art-flipper"
  },
  {
    id: "hid-lab",
    name: "USB HID Learning Board",
    category: "security lab",
    categoryLabel: "Security lab",
    price: 24,
    description: "Explore how computers handle USB input with harmless, consent-based demos.",
    code: "ET / 006",
    badge: "Learn safely",
    tone: "lilac",
    art: "HID",
    artClass: "art-usb"
  },
  {
    id: "rfid-kit",
    name: "RFID Lab Starter Kit",
    category: "security lab",
    categoryLabel: "Security lab",
    price: 19.5,
    description: "Practice tag reading concepts with your own test tags and reader hardware.",
    code: "ET / 007",
    badge: "",
    tone: "blue",
    art: "RFID",
    artClass: "art-rfid"
  },
  {
    id: "nfc-kit",
    name: "NFC Learning Kit",
    category: "security lab",
    categoryLabel: "Security lab",
    price: 22,
    description: "Explore NFC basics using personal tags and an isolated learning setup.",
    code: "ET / 008",
    badge: "",
    tone: "lilac",
    art: "NFC",
    artClass: "art-nfc"
  }
];

const productGrid = document.querySelector("#product-grid");
const emptyState = document.querySelector("#empty-state");
const searchInput = document.querySelector("#search");
const sortSelect = document.querySelector("#sort-products");
const filterButtons = [...document.querySelectorAll(".filter-button")];
const cartDialog = document.querySelector("#cart-dialog");
const cartItems = document.querySelector("#cart-items");
const cartEmpty = document.querySelector("#cart-empty");
const cartCount = document.querySelector("#cart-count");
const cartSubtotal = document.querySelector("#cart-subtotal");
const cart = new Map();
let activeFilter = "all";

const money = (amount) => `$${amount.toFixed(2)}`;

function renderProducts() {
  const search = searchInput.value.trim().toLowerCase();
  const matchingProducts = products
    .filter((product) => activeFilter === "all" || product.category === activeFilter)
    .filter((product) => `${product.name} ${product.categoryLabel} ${product.description}`.toLowerCase().includes(search))
    .sort((a, b) => {
      if (sortSelect.value === "price-low") return a.price - b.price;
      if (sortSelect.value === "price-high") return b.price - a.price;
      return products.indexOf(a) - products.indexOf(b);
    });

  productGrid.innerHTML = matchingProducts.map((product) => `
    <article class="product-card">
      <div class="product-visual tone-${product.tone}">
        <span class="product-code">${product.code}</span>
        ${product.badge ? `<span class="product-badge">${product.badge}</span>` : ""}
        <div class="product-art ${product.artClass}" aria-hidden="true"><span>${product.art}</span></div>
      </div>
      <div class="product-info">
        <p class="product-category">${product.categoryLabel}</p>
        <div class="product-title-row"><h3 class="product-title">${product.name}</h3><span class="product-price">${money(product.price)}</span></div>
        <p class="product-description">${product.description}</p>
        <button class="add-button" type="button" data-add="${product.id}" aria-label="Add ${product.name} to bag">Add to bag <span aria-hidden="true">+</span></button>
      </div>
    </article>
  `).join("");
  emptyState.hidden = matchingProducts.length > 0;
}

function renderCart() {
  let totalCount = 0;
  let subtotal = 0;
  cartItems.innerHTML = [...cart.entries()].map(([id, quantity]) => {
    const product = products.find((item) => item.id === id);
    totalCount += quantity;
    subtotal += product.price * quantity;
    return `
      <div class="cart-line">
        <div><strong>${product.name}</strong><small>${money(product.price)} each</small></div>
        <div class="cart-line-controls">
          <button type="button" data-cart-change="${id}" data-amount="-1" aria-label="Remove one ${product.name}">−</button>
          <span>${quantity}</span>
          <button type="button" data-cart-change="${id}" data-amount="1" aria-label="Add one ${product.name}">+</button>
          <span class="cart-line-price">${money(product.price * quantity)}</span>
        </div>
      </div>
    `;
  }).join("");
  cartCount.textContent = totalCount;
  cartSubtotal.textContent = money(subtotal);
  cartEmpty.hidden = totalCount > 0;
  cartItems.hidden = totalCount === 0;
}

filterButtons.forEach((button) => {
  button.addEventListener("click", () => {
    activeFilter = button.dataset.filter;
    filterButtons.forEach((item) => {
      const selected = item === button;
      item.classList.toggle("active", selected);
      item.setAttribute("aria-pressed", String(selected));
    });
    renderProducts();
  });
});

document.querySelectorAll("[data-filter-link]").forEach((link) => {
  link.addEventListener("click", () => {
    const target = link.dataset.filterLink;
    const matchingButton = filterButtons.find((button) => button.dataset.filter === target);
    if (matchingButton) matchingButton.click();
  });
});

searchInput.addEventListener("input", renderProducts);
sortSelect.addEventListener("change", renderProducts);

productGrid.addEventListener("click", (event) => {
  const button = event.target.closest("[data-add]");
  if (!button) return;
  const id = button.dataset.add;
  cart.set(id, (cart.get(id) || 0) + 1);
  renderCart();
  button.innerHTML = "Added <span aria-hidden=\"true\">✓</span>";
  window.setTimeout(() => {
    if (button.isConnected) button.innerHTML = "Add to bag <span aria-hidden=\"true\">+</span>";
  }, 900);
});

cartItems.addEventListener("click", (event) => {
  const button = event.target.closest("[data-cart-change]");
  if (!button) return;
  const id = button.dataset.cartChange;
  const quantity = (cart.get(id) || 0) + Number(button.dataset.amount);
  if (quantity > 0) cart.set(id, quantity);
  else cart.delete(id);
  renderCart();
});

document.querySelector("#cart-open").addEventListener("click", () => cartDialog.showModal());
document.querySelector("#cart-close").addEventListener("click", () => cartDialog.close());
cartDialog.addEventListener("click", (event) => {
  if (event.target === cartDialog) cartDialog.close();
});

renderProducts();
renderCart();
