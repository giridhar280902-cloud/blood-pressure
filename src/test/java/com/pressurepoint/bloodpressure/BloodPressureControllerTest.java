package com.pressurepoint.bloodpressure;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.Map;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import org.springframework.ui.ExtendedModelMap;
import org.springframework.ui.Model;

import com.pressurepoint.bloodpressure.BloodPressureClassifier.Category;
import com.pressurepoint.bloodpressure.BloodPressureClassifier.Result;

class BloodPressureControllerTest {

    private BloodPressureController controller;
    private Model model;

    @BeforeEach
    void setUp() {
        controller = new BloodPressureController();
        model = new ExtendedModelMap();
    }

    @Test
    void returnsHomePage() {
        assertEquals("index", controller.home());
    }

    @Test
    void showsNormalResultAndBarMarkersForValidReading() {

        String view = controller.checkReading("118", "76", model);

        assertEquals("index", view);

        Result result = (Result) model.getAttribute("result");

        assertNotNull(result);
        assertEquals(Category.NORMAL, result.overallCategory());
        assertEquals(118, result.systolic());
        assertEquals(76, result.diastolic());

        assertEquals("normal", model.getAttribute("statusClass"));
        assertEquals(41, model.getAttribute("systolicPosition"));
        assertEquals(45, model.getAttribute("diastolicPosition"));

        assertTrue(getErrors().isEmpty());
    }

    @ParameterizedTest
    @CsvSource({
        "70, 40",
        "190, 100",
        "120, 40",
        "120, 100",
        "118, 80"
    })
    void acceptsValidBoundaryReadings(
            String systolic, String diastolic) {

        controller.checkReading(systolic, diastolic, model);

        assertNotNull(model.getAttribute("result"));
        assertTrue(getErrors().isEmpty());
    }

    @ParameterizedTest
    @CsvSource({
        "69, 50",
        "191, 80",
        "300, 80",
        "-1, 50"
    })
    void rejectsInvalidSystolicReadings(
            String systolic, String diastolic) {

        controller.checkReading(systolic, diastolic, model);

        assertNull(model.getAttribute("result"));

        assertEquals(
                "Enter a value from 70 to 190 mmHg.",
                getErrors().get("systolic"));
    }

    @ParameterizedTest
    @CsvSource({
        "118, 39",
        "118, 101",
        "118, 200",
        "118, -1"
    })
    void rejectsInvalidDiastolicReadings(
            String systolic, String diastolic) {

        controller.checkReading(systolic, diastolic, model);

        assertNull(model.getAttribute("result"));

        assertEquals(
                "Enter a value from 40 to 100 mmHg.",
                getErrors().get("diastolic"));
    }

    @ParameterizedTest
    @CsvSource({
        "76, 76",
        "80, 90",
        "100, 100"
    })
    void rejectsSystolicNotGreaterThanDiastolic(
            String systolic, String diastolic) {

        controller.checkReading(systolic, diastolic, model);

        assertNull(model.getAttribute("result"));

        assertEquals(
                "Systolic pressure should be greater than diastolic pressure.",
                getErrors().get("systolic"));
    }

    @Test
    void rejectsMissingInputs() {

        controller.checkReading(null, null, model);

        assertEquals("Enter your systolic pressure.",
                getErrors().get("systolic"));

        assertEquals("Enter your diastolic pressure.",
                getErrors().get("diastolic"));

        assertNull(model.getAttribute("result"));
    }

    @Test
    void rejectsBlankInputs() {

        controller.checkReading("", " ", model);

        assertTrue(getErrors().containsKey("systolic"));
        assertTrue(getErrors().containsKey("diastolic"));

        assertNull(model.getAttribute("result"));
    }

    @Test
    void rejectsNonIntegerInputs() {

        controller.checkReading("abc", "76.5", model);

        assertEquals("Enter a whole number.",
                getErrors().get("systolic"));

        assertEquals("Enter a whole number.",
                getErrors().get("diastolic"));

        assertNull(model.getAttribute("result"));
    }

    @Test
    void acceptsInputsWithWhitespace() {

        controller.checkReading(" 118 ", " 76 ", model);

        assertNotNull(model.getAttribute("result"));
        assertTrue(getErrors().isEmpty());
    }

    @Test
    void preservesEnteredValuesWhenValidationFails() {

        controller.checkReading("200", "80", model);

        assertEquals("200", model.getAttribute("systolicInput"));
        assertEquals("80", model.getAttribute("diastolicInput"));

        assertNull(model.getAttribute("result"));
    }

    private Map<?, ?> getErrors() {
        return (Map<?, ?>) model.getAttribute("errors");
    }
}