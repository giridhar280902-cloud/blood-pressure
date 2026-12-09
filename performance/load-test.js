import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = __ENV.BASE_URL || 'http://localhost:8009';

export const options = {
    stages: [
        { duration: '20s', target: 10 },
        { duration: '20s', target: 50 },
        { duration: '60s', target: 50 },
        { duration: '20s', target: 0 }
    ],

    thresholds: {
        http_req_duration: ['p(95)<500'],
        http_req_failed: ['rate<0.01'],
        checks: ['rate>0.99']
    }
};

const readings = [
    { systolic: 85, diastolic: 55, expected: 'Low' },
    { systolic: 118, diastolic: 76, expected: 'Ideal' },
    { systolic: 120, diastolic: 80, expected: 'Pre-High' },
    { systolic: 150, diastolic: 90, expected: 'High' }
];

export default function () {

    // Load the application homepage
    const home = http.get(BASE_URL + '/');

    check(home, {
        'homepage returns HTTP 200': (r) => r.status === 200
    });

    // Select a blood pressure reading
    const reading = readings[
        Math.floor(Math.random() * readings.length)
    ];

    // Submit the blood pressure form
    const response = http.post(
        BASE_URL + '/',
        {
            systolic: String(reading.systolic),
            diastolic: String(reading.diastolic)
        },
        {
            headers: {
                'Content-Type': 'application/x-www-form-urlencoded'
            }
        }
    );

    // Validate the response
    check(response, {
        'submission returns HTTP 200': (r) => r.status === 200,

        'correct classification returned': (r) =>
            r.status === 200 &&
            r.html().find('#classification').text().trim()
                === reading.expected,

        'MAP result displayed': (r) =>
            r.status === 200 &&
            r.html().find('#map-value').size() > 0
    });

    // Simulate user think time
    sleep(1);
}