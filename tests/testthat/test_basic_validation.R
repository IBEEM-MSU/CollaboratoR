#' test_basic_validation.R

test_that("tests work", {
  expect_true(TRUE)
})

test_that("can read biomass", {
  skip_if_no_google()
  df <- read_gsheet_by_url(gurl = test_biomass_url, sheet_id = 1, has_description_line = TRUE)
  expect_true(typeof(df)=='list')
  expect_true('ID_new' %in% names(df))

})

test_that("can read example rules", {
  skip_if_no_google()
  yaml_file <- "../../inst/rules/biomass_validation_rules.yaml"
  expect_true(file.exists(yaml_file))
  validation_rules <- validate::validator(.file= yaml_file)
  # in setup test_biomass_url
  df <- read_gsheet_by_url(gurl = test_biomass_url, sheet_id = 1, has_description_line = TRUE)
  c <- validate::confront(df, validation_rules)
  expect_equal( class(c)[1],  "validation")

}
)
