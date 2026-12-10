// Every value you need to change after setting up Dodo Payments lives here.
window.STILL_HERE = {
  // Dodo Payments hosted checkout. Replace PRODUCT_ID with your product's id.
  // Find it in Dodo dashboard > Products > your product > Share / Checkout link.
  checkoutUrl:
    "https://checkout.dodopayments.com/buy/PRODUCT_ID?quantity=1&redirect_url=https://stillhere.app/thanks/",

  price: "$7.50",
  fullPrice: "$15",
  repoUrl: "https://github.com/rajat1106/still-here",
  // Where the signed .dmg lives. A GitHub release asset is fine — the build is
  // not the secret, the licence is.
  downloadUrl: "https://github.com/rajat1106/still-here/releases/latest",
  supportEmail: "hello@stillhere.app",

  // Flip to true only once you have actually notarized a build with a
  // Developer ID certificate. Until then the claim is not true.
  notarized: false,
};
