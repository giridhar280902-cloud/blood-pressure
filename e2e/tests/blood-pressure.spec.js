const { test, expect } = require('@playwright/test');

// Helper function to submit blood pressure readings
async function submitReading(page, systolic, diastolic) {
    await page.locator('#systolic').fill(String(systolic));
    await page.locator('#diastolic').fill(String(diastolic));
    await page.locator('button[type="submit"]').click();
}

// Open the application before each test
test.beforeEach(async ({ page }) => {
    await page.goto('/');
});

// Test 1: Low blood pressure
test('Classify low blood pressure', async ({ page }) => {
    await submitReading(page, 85, 55);

    await expect(page.locator('#classification'))
        .toHaveText(/^low$/i);
});

// Test 2: Ideal blood pressure
test('Classify ideal blood pressure', async ({ page }) => {
    await submitReading(page, 118, 76);

    await expect(page.locator('#classification'))
        .toHaveText(/^ideal$/i);
});

// Test 3: Pre-high blood pressure
test('Classify pre-high blood pressure', async ({ page }) => {
    await submitReading(page, 120, 80);

    await expect(page.locator('#classification'))
        .toHaveText(/^pre-high$/i);
});

// Test 4: High blood pressure
test('Classify high blood pressure', async ({ page }) => {
    await submitReading(page, 150, 90);

    await expect(page.locator('#classification'))
        .toHaveText(/^high$/i);
});

// Test 5: Mean arterial pressure
test('Calculate mean arterial pressure', async ({ page }) => {
    await submitReading(page, 120, 80);

    await expect(page.locator('#map-value'))
        .toContainText('93.3');
});

// Test 6: Invalid blood pressure reading
test('Reject invalid blood pressure reading', async ({ page }) => {
    await submitReading(page, 80, 90);

    const errors = page.locator(
        '#systolic-error:visible, #diastolic-error:visible'
    );

    await expect(errors.first()).toBeVisible();
    await expect(errors.first()).not.toBeEmpty();

    // No classification or MAP should be generated.
    await expect(page.locator('#classification')).toHaveCount(0);
    await expect(page.locator('#map-value')).toHaveCount(0);
});

// Test 7: Reset blood pressure form
test('Reset blood pressure form', async ({ page }) => {
    await submitReading(page, 120, 80);

    // Confirm a valid result exists before resetting.
    await expect(page.locator('#classification'))
        .toHaveText(/^pre-high$/i);

    await page.getByText('Clear reading', {
        exact: true
    }).click();

    // Verify that both inputs have been cleared.
    await expect(page.locator('#systolic')).toHaveValue('');
    await expect(page.locator('#diastolic')).toHaveValue('');

    // Verify that the previous result has been removed.
    await expect(page.locator('#classification')).toHaveCount(0);
    await expect(page.locator('#map-value')).toHaveCount(0);
});