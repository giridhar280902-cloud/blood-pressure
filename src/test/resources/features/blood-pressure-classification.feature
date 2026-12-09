Feature: Blood Pressure Classification

  Scenario Outline: Classify a valid blood pressure reading
    Given a blood pressure reading of <systolic> over <diastolic>
    When the reading is classified
    Then the category should be "<category>"

    Examples:
      | systolic | diastolic | category                |
      | 85       | 55        | Low Blood Pressure      |
      | 89       | 59        | Low Blood Pressure      |
      | 89       | 60        | Ideal Blood Pressure    |
      | 90       | 59        | Ideal Blood Pressure    |
      | 118      | 76        | Ideal Blood Pressure    |
      | 119      | 79        | Ideal Blood Pressure    |
      | 118      | 80        | Pre-High Blood Pressure |
      | 120      | 79        | Pre-High Blood Pressure |
      | 139      | 89        | Pre-High Blood Pressure |
      | 140      | 89        | High Blood Pressure     |
      | 139      | 90        | High Blood Pressure     |
      | 150      | 55        | High Blood Pressure     |
      | 190      | 100       | High Blood Pressure     |
