const languageToggle = document.getElementById("languageToggle");
const menuToggle = document.getElementById("menuToggle");
const mainNav = document.getElementById("mainNav");
let currentLanguage = "en";

function setLanguage(language) {
  currentLanguage = language;
  document.documentElement.lang = language;
  document.querySelectorAll("[data-en][data-sw]").forEach((element) => {
    element.innerHTML = element.dataset[language];
  });
  languageToggle.textContent = language === "en" ? "SW" : "EN";
  languageToggle.setAttribute(
    "aria-label",
    language === "en" ? "Switch to Kiswahili" : "Switch to English"
  );
}

languageToggle.addEventListener("click", () => {
  setLanguage(currentLanguage === "en" ? "sw" : "en");
});

menuToggle.addEventListener("click", () => {
  const isOpen = mainNav.classList.toggle("open");
  menuToggle.setAttribute("aria-expanded", String(isOpen));
  menuToggle.setAttribute("aria-label", isOpen ? "Close navigation" : "Open navigation");
});

mainNav.querySelectorAll("a").forEach((link) => {
  link.addEventListener("click", () => {
    mainNav.classList.remove("open");
    menuToggle.setAttribute("aria-expanded", "false");
  });
});

document.getElementById("year").textContent = new Date().getFullYear();
