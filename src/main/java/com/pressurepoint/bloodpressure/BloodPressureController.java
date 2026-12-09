package com.pressurepoint.bloodpressure;

import java.util.LinkedHashMap;
import java.util.Map;

import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;

import com.pressurepoint.bloodpressure.BloodPressureClassifier.Result;

@Controller
public class BloodPressureController {

    private static final int SYSTOLIC_MIN = 70;
    private static final int SYSTOLIC_MAX = 190;

    private static final int DIASTOLIC_MIN = 40;
    private static final int DIASTOLIC_MAX = 100;

    @GetMapping("/")
    public String home() {
        return "index";
    }

    @PostMapping("/")
    public String checkReading(
            @RequestParam(name = "systolic", required = false)
            String systolicInput,
            @RequestParam(name = "diastolic", required = false)
            String diastolicInput,
            Model model) {

        Map<String, String> errors = new LinkedHashMap<>();

        Integer systolic = parseReading(
                systolicInput, "Systolic",
                SYSTOLIC_MIN, SYSTOLIC_MAX, errors);

        Integer diastolic = parseReading(
                diastolicInput, "Diastolic",
                DIASTOLIC_MIN, DIASTOLIC_MAX, errors);

        if (systolic != null && diastolic != null
                && systolic <= diastolic) {

            errors.put("systolic",
                    "Systolic pressure should be greater than diastolic pressure.");
        }

        model.addAttribute("systolicInput",
                systolicInput == null ? "" : systolicInput);

        model.addAttribute("diastolicInput",
                diastolicInput == null ? "" : diastolicInput);

        model.addAttribute("errors", errors);

        if (errors.isEmpty()) {

            Result result =
                    BloodPressureClassifier.classify(systolic, diastolic);

            model.addAttribute("result", result);

            model.addAttribute("statusClass",
                    result.overallCategory().cssClass());

            model.addAttribute("systolicPosition",
                    markerPosition(systolic, 60, 200));

            model.addAttribute("diastolicPosition",
                    markerPosition(diastolic, 40, 120));
        }

        return "index";
    }

    private static Integer parseReading(
            String rawValue,
            String label,
            int minimum,
            int maximum,
            Map<String, String> errors) {

        String field = label.toLowerCase(java.util.Locale.ROOT);

        if (rawValue == null || rawValue.isBlank()) {
            errors.put(field, "Enter your " + field + " pressure.");
            return null;
        }

        final int value;

        try {
            value = Integer.parseInt(rawValue.trim());

        } catch (NumberFormatException exception) {
            errors.put(field, "Enter a whole number.");
            return null;
        }

        if (value < minimum || value > maximum) {
            errors.put(field,
                    "Enter a value from " + minimum
                    + " to " + maximum + " mmHg.");
            return null;
        }

        return value;
    }

    private static int markerPosition(
            int value,
            int scaleMinimum,
            int scaleMaximum) {

        return Math.max(0, Math.min(100,
                (value - scaleMinimum) * 100
                / (scaleMaximum - scaleMinimum)));
    }
}