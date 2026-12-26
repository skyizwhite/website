(defsystem "website-tests"
  :class :package-inferred-system
  :pathname "tests"
  :depends-on ("rove"
               "website-tests/api/revalidate"
               "website-tests/app"
               "website-tests/components/metadata"
               "website-tests/lib/asset-cache"
               "website-tests/lib/contact"
               "website-tests/lib/http"
               "website-tests/lib/liked-posts"
               "website-tests/lib/likes"
               "website-tests/lib/string"
               "website-tests/lib/time")
  :perform (test-op (o c) (symbol-call :rove :run c :style :dot)))
