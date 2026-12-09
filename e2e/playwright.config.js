const { defineConfig, devices } = require('@playwright/test');

module.exports = defineConfig({
    testDir: './tests',
    fullyParallel: false,
    workers: 1,
    retries: 0,
    timeout: 30000,

    reporter: [
        ['list'],
        ['html', { open: 'never' }],
        ['junit', { outputFile: 'reports/junit.xml' }]
    ],

    use: {
        baseURL: process.env.BASE_URL || 'http://localhost:8009',
        screenshot: 'only-on-failure',
        video: 'retain-on-failure',
        trace: 'retain-on-failure'
    },

    projects: [
        {
            name: 'chromium',
            use: { ...devices['Desktop Chrome'] }
        }
    ]
});