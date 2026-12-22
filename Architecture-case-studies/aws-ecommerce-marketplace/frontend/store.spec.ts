import { test, expect } from "@playwright/test";

test("shop, check out and reopen a receipt", async ({ page }) => {
  const click = (name: string) =>
    page.getByRole("button", { name, exact: true }).click();
  await page.goto("/");
  await expect(page.getByText("Cloud Mug")).toBeVisible();
  await page.getByRole("searchbox").fill("cloud");
  await expect(page.locator("article")).toHaveCount(1);
  await click("Save Cloud Mug");
  await page.getByRole("searchbox").clear();
  await page.locator(".filters").getByText("Saved").click();
  await expect(page.locator("article")).toHaveCount(1);
  await page.getByText("Cloud Mug").click();
  await click("Add to bag");
  await click("Increase");
  await expect(
    page
      .getByText("$64.00", { exact: true })
      .or(page.getByText("$64", { exact: true }))
      .first(),
  ).toBeVisible();
  await click("Checkout");
  await page.getByRole("button", { name: /Place order/ }).click();
  await click("Simulate approval");
  await expect(page.getByText("Simulation approved")).toBeVisible();
  await click("View orders");
  await page.getByText("View receipt").first().click();
  await expect(page.getByText("Simulation approved")).toBeVisible();
});
test("mobile seller creates a listing with a photo, updates stock and archives it", async ({
  page,
}) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto("/");
  await expect(page.getByText("Cloud Mug")).toBeVisible();
  expect(
    await page.evaluate(() => document.body.scrollWidth <= innerWidth),
  ).toBeTruthy();
  const click = (name: string) =>
    page.getByRole("button", { name, exact: true }).click();
  await click("Seller studio");
  await click("Save profile");
  await expect(page.getByText("Profile saved.")).toBeVisible();
  await click("New listing");
  const name = "Test object " + Date.now();
  await page.getByLabel("Product name").fill(name);
  await page.getByLabel("SKU").fill("SKU" + Date.now());
  await page.getByLabel("Stock").fill("8");
  await page.getByLabel("Price (USD)").fill("15.99");
  await page.getByLabel("Image (JPEG").setInputFiles("public/room.png");
  await click("Save listing");
  const line = page.locator(".line").filter({ hasText: name });
  await expect(line.locator(".photo")).toHaveCSS("background-image", /blob:/);
  await line.getByText("Edit").click();
  await page.getByLabel("Stock").fill("4");
  await click("Save listing");
  await expect(line).toContainText("4 in stock");
  await line.getByText("Edit").click();
  page.once("dialog", (d) => d.accept());
  await click("Archive listing");
  await expect(line).toContainText("Archived");
});
