package com.pressurepoint.bloodpressure;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertFalse;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import com.pressurepoint.bloodpressure.BloodPressureClassifier.Category;
import com.pressurepoint.bloodpressure.BloodPressureClassifier.Result;

class BloodPressureClassifierTest {

    @ParameterizedTest
    @CsvSource({
        "70, 40, LOW",
        "85, 55, LOW",
        "89, 59, LOW",
        "89, 60, NORMAL",
        "90, 59, NORMAL",
        "118, 76, NORMAL",
        "119, 79, NORMAL",
        "118, 80, ELEVATED",
        "120, 79, ELEVATED",
        "125, 76, ELEVATED",
        "130, 75, ELEVATED",
        "139, 89, ELEVATED",
        "140, 89, HIGH",
        "139, 90, HIGH",
        "118, 95, HIGH",
        "150, 55, HIGH",
        "190, 100, HIGH"
    })
    void classifiesBloodPressureCorrectly(
            int systolic,
            int diastolic,
            Category expected) {

        Result result =
                BloodPressureClassifier.classify(systolic, diastolic);

        assertEquals(expected, result.overallCategory());
    }

    @Test
    void classifiesIndividualReadingsCorrectly() {
        Result result =
                BloodPressureClassifier.classify(118, 80);

        assertEquals(Category.NORMAL, result.systolicCategory());
        assertEquals(Category.ELEVATED, result.diastolicCategory());
        assertEquals(Category.ELEVATED, result.overallCategory());
    }

    @Test
    void reportsUrgentVeryHighReading() {
        Result result =
                BloodPressureClassifier.classify(180, 100);

        assertTrue(result.urgent());
        assertEquals(Category.HIGH, result.overallCategory());
    }

    @Test
    void normalReadingIsNotUrgent() {
        Result result =
                BloodPressureClassifier.classify(118, 76);

        assertFalse(result.urgent());
    }

    @Test
    void preservesOriginalReading() {
        Result result =
                BloodPressureClassifier.classify(118, 76);

        assertEquals(118, result.systolic());
        assertEquals(76, result.diastolic());
    }

    @Test
    void returnsCategoryLabels() {
        assertEquals("Normal", Category.NORMAL.label());
        assertEquals("normal", Category.NORMAL.cssClass());
    }
}