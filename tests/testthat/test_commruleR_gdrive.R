#' test_CollaboratoR_gdrive.R


test_new_id <- 1943

test_url <- Sys.getenv('TEST_URL') # "https://docs.google.com/spreadsheets/d/1-eMIuFa0d8MyUOzwnJ6nffa4wa4ImDwut6Z5SIqOIPk/edit?gid=0#gid=0"

test_that("tests work", {
  expect_true(TRUE)
})


test_that("get_drive_email prefers the argument, then PROJECT_EMAIL", {
  withr::local_envvar(PROJECT_EMAIL = "env@example.com")
  expect_equal(get_drive_email("arg@example.com"), "arg@example.com")
  expect_equal(get_drive_email(), "env@example.com")
})

test_that("get_drive_email falls back to gargle default when nothing is set", {
  withr::local_envvar(PROJECT_EMAIL = "")
  expect_equal(get_drive_email(), gargle::gargle_oauth_email())
})

test_that("remove_comment_line removes line 2 and keeps the rest", {
  f <- withr::local_tempfile(fileext = ".csv")
  writeLines(c("a,b", "description,description", "1,2", "3,4"), f)
  out <- remove_comment_line(f, line_numbers = 2)
  expect_equal(out, f)
  expect_equal(readLines(f), c("a,b", "1,2", "3,4"))
})

test_that("can setup auth to google drive", {
  skip_if_no_google()
  expect_true(gdrive_setup())
  expect_true(googledrive::drive_has_token())
  expect_true(googlesheets4::gs4_has_token())
})

test_that("can get gs file spec from url", {
  skip_if_no_google()
  skip_if(test_url == "", "TEST_URL not set")
  result <- get_gsfile(file_name_or_url=test_url)
  expect_true(!is.null(result))
  # todo: use regex test, which I can find that returns the whole string
  expect_type(googledrive::as_id(result), "character")

  # check that the google drive id is just alpha number using str_extract output having same length as id
  file_id = googledrive::as_id(result)
  expect_equal(nchar(file_id), 44)
})

test_that("can get gs file spec", {
  skip_if_no_google()
  skip_if(Sys.getenv('PROJECT_SHARE_DRIVE') == "", "PROJECT_SHARE_DRIVE not set")
  test_drive_path <- 'CommAssemblyRULES'
  test_drive_file <-'Year Mapping'
  shared_drive = Sys.getenv('PROJECT_SHARE_DRIVE')
  result <- get_gsfile(file_name_or_url=test_drive_file, shared_drive=shared_drive, drive_path=test_drive_path)
  expect_true(!is.null(result))
  # todo: use regex test, which I can find that returns the whole string
  expect_type(googledrive::as_id(result), "character")

  # check that the google drive id is just alpha number using str_extract output having same length as id
  file_id = googledrive::as_id(result)
  rematch <- stringr::str_extract( file_id, stringr::regex('[a-zA-Z0-9\\-]*'))
  expect_equal(nchar(file_id), nchar(rematch))
})

test_that("can download_csv_file", {
  skip_if_no_google()
  skip_if(Sys.getenv('PROJECT_SHARE_DRIVE') == "", "PROJECT_SHARE_DRIVE not set")
  test_drive_path <- 'CommAssemblyRULES'
  test_drive_file <- 'Year Mapping'
  shared_drive = Sys.getenv('PROJECT_SHARE_DRIVE')
  result <-read_gcsv(file_name_or_url =test_drive_file, shared_drive=shared_drive, drive_path=test_drive_path)
  expect_true(!is.null(result))
})

