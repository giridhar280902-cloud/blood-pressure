Feature: Blood Pressure Classification

  Scenario: High starts at a systolic reading of 140
    Given a blood pressure reading of 140 over 80
    When the reading is classified
    Then the category should be "High Blood Pressure"

  Scenario: A diastolic reading of 80 is Pre-High when systolic is 118
    Given a blood pressure reading of 118 over 80
    When the reading is classified
    Then the category should be "Pre-High Blood Pressure"
