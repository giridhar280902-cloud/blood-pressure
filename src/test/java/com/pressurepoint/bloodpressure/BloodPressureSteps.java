package com.pressurepoint.bloodpressure;

import static org.junit.jupiter.api.Assertions.assertEquals;

import com.pressurepoint.bloodpressure.BloodPressureClassifier.Category;

import io.cucumber.java.en.Given;
import io.cucumber.java.en.Then;
import io.cucumber.java.en.When;

public class BloodPressureSteps {

    private int systolic;
    private int diastolic;
    private Category actualCategory;

    @Given("a blood pressure reading of {int} over {int}")
    public void givenReading(int systolic, int diastolic) {
        this.systolic = systolic;
        this.diastolic = diastolic;
    }

    @When("the reading is classified")
    public void classifyReading() {
        actualCategory = BloodPressureClassifier
                .classify(systolic, diastolic)
                .overallCategory();
    }

    @Then("the category should be {string}")
    public void checkCategory(String label) {
        Category expected = switch (label) {
            case "Low Blood Pressure" -> Category.LOW;
            case "Ideal Blood Pressure" -> Category.NORMAL;
            case "Pre-High Blood Pressure" -> Category.ELEVATED;
            case "High Blood Pressure" -> Category.HIGH;
            default -> throw new IllegalArgumentException(
                    "Unknown category: " + label);
        };

        assertEquals(expected, actualCategory);
    }
}