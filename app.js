const products = window.productCatalog;

const productGrid = document.querySelector("#product-grid");
const emptyState = document.querySelector("#empty-state");
const searchInput = document.querySelector("#search");
const sortSelect = document.querySelector("#sort-products");
const filterButtons = [...document.querySelectorAll(".filter-button")];
const cartDialog = document.querySelector("#cart-dialog");
const productDialog = document.querySelector("#product-dialog");
const productDetail = document.querySelector("#product-detail");
const cartItems = document.querySelector("#cart-items");
const cartEmpty = document.querySelector("#cart-empty");
const cartCount = document.querySelector("#cart-count");
const cartSubtotal = document.querySelector("#cart-subtotal");
const cart = new Map();
let activeFilter = "all";

const money = (amount) => new Intl.NumberFormat("en-CA", {
  style: "currency",
  currency: "CAD"
}).format(amount);

function productSearchText(product) {
  return [
    product.sku,
    product.name,
    product.categoryLabel,
    product.description,
    product.overview,
    ...product.specs.flat(),
    ...product.inTheBox,
    ...product.projectIdeas,
    ...product.compatibility,
    product.notes
  ].join(" ").toLowerCase();
}

function renderProducts() {
  const search = searchInput.value.trim().toLowerCase();
  const matchingProducts = products
    .filter((product) => activeFilter === "all" || product.category === activeFilter)
    .filter((product) => productSearchText(product).includes(search))
    .sort((a, b) => {
      if (sortSelect.value === "price-low") return a.price - b.price;
      if (sortSelect.value === "price-high") return b.price - a.price;
      return products.indexOf(a) - products.indexOf(b);
    });

  productGrid.innerHTML = matchingProducts.map((product) => `
    <article class="product-card">
      <div class="product-visual tone-${product.tone}">
        <span class="product-code">${product.sku}</span>
        ${product.badge ? `<span class="product-badge">${product.badge}</span>` : ""}
        <div class="product-art ${product.artClass}" aria-hidden="true"><span>${product.art}</span></div>
        <span class="gallery-count" aria-label="Three representative gallery images">03 VIEWS</span>
      </div>
      <div class="product-info">
        <p class="product-category">${product.categoryLabel}</p>
        <div class="product-title-row"><h3 class="product-title">${product.name}</h3><span class="product-price">${money(product.price)}</span></div>
        <p class="product-description">${product.description}</p>
        <div class="product-actions">
          <button class="details-button" type="button" data-details="${product.id}">Specs & gallery <span aria-hidden="true">↗</span></button>
          <button class="add-button" type="button" data-add="${product.id}" aria-label="Add ${product.name} to bag">Add to bag <span aria-hidden="true">+</span></button>
        </div>
      </div>
    </article>
  `).join("");
  emptyState.hidden = matchingProducts.length > 0;
  document.querySelector("#catalog-count").textContent = String(products.length);
  document.querySelector("#all-count").textContent = String(products.length).padStart(2, "0");
  document.querySelectorAll("[data-filter-count]").forEach((count) => {
    count.textContent = String(products.filter((product) => product.category === count.dataset.filterCount).length).padStart(2, "0");
  });
}

function renderProductDetails(product, imageIndex = 0) {
  const image = product.gallery[imageIndex];
  productDetail.innerHTML = `
    <div class="detail-gallery">
      <figure class="detail-main-image">
        <img src="${image.src}" alt="${image.alt}" loading="lazy">
        <figcaption>${image.caption} · <a href="${image.creditUrl}" target="_blank" rel="noreferrer">Unsplash license</a></figcaption>
      </figure>
      <div class="detail-thumbnails" role="group" aria-label="Representative product gallery">
        ${product.gallery.map((photo, index) => `
          <button class="detail-thumbnail ${index === imageIndex ? "active" : ""}" type="button" data-photo-index="${index}" aria-label="Show representative image ${index + 1}" aria-pressed="${index === imageIndex}">
            <img src="${photo.src}" alt="" loading="lazy">
            <span>0${index + 1}</span>
          </button>
        `).join("")}
      </div>
      <p class="photo-disclaimer">Representative electronics imagery only—not exact product photography or a promise of included accessories. Confirm the exact model and package before ordering.</p>
    </div>
    <div class="detail-copy">
      <div class="detail-topline"><span>${product.categoryLabel}</span><span>${product.sku}</span></div>
      <h2 id="product-dialog-title">${product.name}</h2>
      <p class="detail-price">${money(product.price)} <span>sample price · CAD</span></p>
      <p class="detail-overview">${product.overview}</p>
      <div class="detail-pills"><span>Sample catalog listing</span><span>Verify exact revision</span><span>Checkout disabled</span></div>
      <button class="button button-dark detail-add" type="button" data-detail-add="${product.id}">Add to bag <span aria-hidden="true">+</span></button>
      <section class="detail-section">
        <h3>Technical details</h3>
        <dl class="spec-list">${product.specs.map(([label, value]) => `<div><dt>${label}</dt><dd>${value}</dd></div>`).join("")}</dl>
      </section>
      <div class="detail-columns">
        <section class="detail-section">
          <h3>What’s in the box</h3>
          <ul>${product.inTheBox.map((item) => `<li>${item}</li>`).join("")}</ul>
        </section>
        <section class="detail-section">
          <h3>Build ideas</h3>
          <ul>${product.projectIdeas.map((idea) => `<li>${idea}</li>`).join("")}</ul>
        </section>
      </div>
      <section class="detail-section">
        <h3>Compatibility & setup</h3>
        <ul>${product.compatibility.map((item) => `<li>${item}</li>`).join("")}</ul>
      </section>
      <section class="detail-section detail-notes">
        <h3>Before you build</h3>
        <p>${product.notes}</p>
      </section>
    </div>
  `;
  productDialog.setAttribute("aria-labelledby", "product-dialog-title");
}

function addProductToCart(id, button) {
  const product = products.find((item) => item.id === id);
  if (!product) return;
  cart.set(id, (cart.get(id) || 0) + 1);
  renderCart();
  if (button) {
    const originalContent = button.innerHTML;
    button.innerHTML = "Added <span aria-hidden=\"true\">✓</span>";
    window.setTimeout(() => {
      if (button.isConnected) button.innerHTML = originalContent;
    }, 900);
  }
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
  const detailsButton = event.target.closest("[data-details]");
  if (detailsButton) {
    const product = products.find((item) => item.id === detailsButton.dataset.details);
    if (product) {
      renderProductDetails(product);
      productDialog.showModal();
    }
    return;
  }
  const button = event.target.closest("[data-add]");
  if (!button) return;
  addProductToCart(button.dataset.add, button);
});

productDetail.addEventListener("click", (event) => {
  const thumbnail = event.target.closest("[data-photo-index]");
  if (thumbnail) {
    const productId = productDetail.querySelector("[data-detail-add]").dataset.detailAdd;
    const product = products.find((item) => item.id === productId);
    if (product) renderProductDetails(product, Number(thumbnail.dataset.photoIndex));
    return;
  }
  const addButton = event.target.closest("[data-detail-add]");
  if (addButton) addProductToCart(addButton.dataset.detailAdd, addButton);
});

productDetail.addEventListener("error", (event) => {
  if (event.target instanceof HTMLImageElement) {
    event.target.closest("figure, button")?.classList.add("image-unavailable");
  }
}, true);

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
document.querySelector("#product-close").addEventListener("click", () => productDialog.close());
cartDialog.addEventListener("click", (event) => {
  if (event.target === cartDialog) cartDialog.close();
});
productDialog.addEventListener("click", (event) => {
  if (event.target === productDialog) productDialog.close();
});

renderProducts();
renderCart();
