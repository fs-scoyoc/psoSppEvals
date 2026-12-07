install.packages("arcgisbinding", repos="https://r.esri.com", type="win.binary")
remotes::install_github("fs-scoyoc/psoGIStools")
remotes::install_github("fs-scoyoc/psoSppEvals")
remotes::install_github("fs-scoyoc/mpsgSEdata")


# library("devtools")
# library("usethis")
# packageVersion("devtools")

# create_package("~/path/to/package")
# use_r("get_gbif") # creates and/or opens a script
# use_mit_license() # set license

# Workflow ----
devtools::test()

devtools::document() # Update package documentation

devtools::check() # Check for package errors

devtools::load_all() # load package in development mode


# TESTING
data(sp_list_ex)

# Pull taxonomies using taxon ID
spp_list <- get_taxon_ids(sp_list_ex)
spp_tax1 <- get_taxonomies(spp_list, query_field = "taxon_id")
# Pull taxonomies using scientific name
spp_tax2 <- get_taxonomies(sp_list_ex, query_field = "scientific_name")

# Pull taxonomies and synonyms using scientific name
synonyms_1 <- get_taxonomies_synonyms(sp_list_ex,
                                      query_field = "scientific_name")
# Pull taxonomies and synonyms using taxon ID
synonyms_2 <- get_taxonomies_synonyms(spp_list = spp_list,
                                      query_field = 'taxon_id')

devtools::install() # manually test


#-- Add, commit, and push package to GITHub in the terminal
# git pull
# git add .
# git commit -m "message"
# git push
#-- Switch to main branch and merge master to main.
# git checkout main
# git merge origin/master


library('psoSppEvals')
ls(package:psoSppEvals) |> sort()

?read_edw_lyr
?get_taxonomies
?build_basemap_data
?get_basemap_data

get_taxonomies(sp_list_ex[1:10, ])


