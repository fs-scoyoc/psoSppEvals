# Functions in this script:
# -   get_taxon_ids()
# -   get_taxonomies()
# -   get_synonyms()
# -   get_taxonomies_synonyms()
# -   correct_taxon_ids()


#' Assign taxon ID's to scientific names
#' 
#' This function assigns taxon ID's to scientific names using the GBIF taxonomic
#'     backbone database. The `taxon_id` variable is the GBIF taxon ID for the 
#'     given scientific name that is linked to synonyms and the full taxonomy 
#'     from the GBIF backbone taxonomies database. The taxon ID allows multiple 
#'     data sets with varying vintages of taxonomic synonyms to be joined at the 
#'     current species level.
#'
#' @param spp_list A data frame containing valid scientific species names.
#' @param query_field The name of the variable with valid scientific names or 
#'     taxonomic ID's. Default is *scientific_name*.
#' @param correct Logical. If TRUE, `correct_taxon_ids()` is used to correct 
#'     known issues with taxon ID's and scientific names. If FALSE, no 
#'     corrections are made to the output. Default is TRUE.
#'
#' @returns A [tibble::tibble()] of the input data frame with the taxon ID 
#'     appended to the left of the data frame.
#' @seealso [taxize::get_gbifid()]
#' 
#' @export
#'
#' @examples
#' library('psoSppEvals')
#' 
#' library(psoSppEvals)
#' 
#' # Read example species data into R
#' data(sp_list_ex)
#' 
#' # Pull taxon IDs
#' spp_list = get_taxon_ids(sp_list_ex)
#' 
get_taxon_ids <- function(spp_list, query_field = "scientific_name", 
                          correct = TRUE){
  # spp_list = psoSppEvals::sp_list_ex
  # query_field = 'scientific_name'; correct = TRUE
  
  #-- Get list of distinct species
  distinct_sp = spp_list |>
    dplyr::select(dplyr::any_of(query_field)) |>
    dplyr::distinct()
  # Clean Names
  distinct_sp$clean_name = dplyr::pull(distinct_sp, query_field) |> 
    clean_spp_name()
  # Get Taxon ID's
  distinct_sp$taxon_id <- taxize::get_gbifid(
    distinct_sp$clean_name, ask = FALSE, rows = 1, messages = FALSE
  ) |> 
    as.character()
  
  #-- Optional: Correct Scientific Names with known Errors
  if(correct) {
    # Read corrected names data frame
    cns = psoSppEvals::name_corrections
    # Match scientific names
    mns = match(distinct_sp$clean_name, cns$errored_name)
    # Correct scientific names
    distinct_sp$clean_name[!is.na(mns)] = cns$corrected_name[mns[!is.na(mns)]]
    # Correct taxon_ids
    distinct_sp$taxon_id[!is.na(mns)] = cns$taxon_id[mns[!is.na(mns)]]
  }
  
  #-- Assemble data and return
  dat = dplyr::left_join(spp_list, distinct_sp, by = query_field,
                         relationship = 'many-to-many') |> 
    dplyr::select(taxon_id, colnames(spp_list))
  return(dat)
}


#' Get Taxonomies from GBIF
#'
#' This function adds taxonomy information from GBIF to any data frame that has
#'     valid scientific names. If a `taxon_id` variable is not present, this 
#'     function pull the GBIF taxon ID for a given scientific name from the GBIF 
#'     backbone taxonomies database, then pulls the taxonomic hierarchies for 
#'     each species.
#'
#' @param spp_list A data frame containing valid scientific species names.
#' @param query_field The name of the variable with valid scientific names or 
#'     taxonomic ID's. The taxon ID variable must be labeled *taxon_id* and be
#'     valid GBIF taxon ID's from this function. Scientific name variables can 
#'     be labeled anything. Default is *scientific_name*.
#' @param correct Logical. If TRUE, `correct_taxon_ids()` is used to correct 
#'     known issues with taxon ID's and scientific names. If FALSE, no 
#'     corrections are made to the output. Default is TRUE.
#'
#' @returns A [tibble::tibble()]
#' @seealso [get_taxon_ids()], [taxize::classification()], 
#'     [taxize::gbif_name_usage()], [correct_taxon_ids()]
#' @export
#'
#' @examples
#' library(psoSppEvals)
#' 
#' # Read example species data into R
#' data(sp_list_ex)
#' 
#' # Pull taxonomies using scientific name
#' spp_tax1 <- get_taxonomies(sp_list_ex, query_field = "scientific_name")
#' 
#' # Pull taxonomies using taxon ID
#' spp_list <- get_taxon_ids(sp_list_ex)
#' spp_tax2 <- get_taxonomies(spp_list, query_field = "taxon_id")
get_taxonomies <- function(spp_list, query_field = "scientific_name", 
                           correct = TRUE) {

  # spp_list = psoSppEvals::sp_list_ex
  # query_field = 'scientific_name'; correct = TRUE
  # spp_list = spp_tax1[, 1:3]; query_field = 'taxon_id'; correct = TRUE
  
  var_order = c("taxon_id", taxonomy_vars)
  
  if (query_field == 'taxon_id') {
    sp_l = spp_list
    taxon_ids = unique(sp_l$taxon_id)[!is.na(unique(sp_l$taxon_id))]
  } else {
    message("Assigning taxon IDs")
    sp_l = psoSppEvals::get_taxon_ids(spp_list = spp_list, 
                                      query_field = query_field,
                                      correct = correct)
    taxon_ids = unique(sp_l$taxon_id)[!is.na(unique(sp_l$taxon_id))]
  }
  
  #-- Build taxonomic heirarchy data set
  message("Pulling taxonomic heirarchies from the GBIG Backbone Taxonomy")
  heirarchy = lapply(taxon_ids, function(t_id){
    # t_id = taxon_ids[23]
    tryCatch({
      taxonomy_list = taxize::classification(t_id, db = "gbif")
      taxonomy_info = taxize::gbif_name_usage(key = t_id, data = 'all')
      if (!is.null(taxonomy_info$data)) {
        tl = taxonomy_list[[1]] |> 
          dplyr::select(rank, name) |> 
          tidyr::pivot_wider(names_from = rank, values_from = name)
        t_dat = taxonomy_info |> 
          dplyr::bind_cols() |> 
          dplyr::mutate(taxon_id = t_id) |> 
          dplyr::select(!dplyr::any_of(colnames(tl))) |> 
          cbind(tl) |> 
          suppressMessages()
        return(t_dat)
      }
    })
  }) |>
    dplyr::bind_rows() |> 
    dplyr::mutate(authorship = gsub("\\(", "", authorship),
                  authorship = gsub("\\)", "", authorship)) |>
    dplyr::rename('vernacular_name' = vernacularName, 
                  'canonical_name' = canonicalName) |> 
    dplyr::select(dplyr::any_of(var_order)) |> 
    tibble::tibble() |> 
    suppressMessages() |> 
    suppressWarnings()
  
  #-- Assemble final data set
  dat = dplyr::left_join(sp_l, heirarchy, by = 'taxon_id', 
                         relationship = 'many-to-many') |> 
    dplyr::mutate(
      duplicated_taxon = ifelse(duplicated(taxon_id) |
                                  duplicated(taxon_id, fromLast = TRUE),
                                "Yes", "No")
    ) |>
    dplyr::select(dplyr::any_of(c(colnames(sp_l), var_order)))
  
  # Return Data
  return(dat)
}


#' Get Taxonomic Synonyms
#'
#' This function queries synonyms from the GBIF Backbone taxonomy. It will only
#'     return synonyms for unique taxon ID's (i.e., duplicated taxon ID's will
#'     not be queried).
#'
#' @param spp_list Species list with taxon ID's from `get_taxon_ids()`.
#'
#' @returns A [tibble::tibble()]
#' @seealso [get_taxon_ids()], [rgbif::name_usage()]
#' 
#' @export
#'
#' @examples
#' library(psoSppEvals)
#' 
#' # Assign taxon IDs to species
#' spp_data <- sp_list_ex |> get_taxonomies('scientific_name')
#' 
#' # Pull synonyms
#' synonyms <- get_synonyms(spp_data)
get_synonyms <- function(spp_list) {
  t_ids = unique(spp_list$taxon_id)
  syn_dat = lapply(t_ids[!is.na(t_ids)], function(t_id){
    # t_id = taxon_ids[1]
    tryCatch({
      synonyms_info = rgbif::name_usage(key = t_id, data = "synonyms") |> 
        suppressWarnings()
      if (!is.null(synonyms_info$data)) {
        s = synonyms_info$data |> dplyr::mutate(taxon_id =  t_id)
      }
    })
  }) |>
    dplyr::bind_rows() |> 
    dplyr::mutate(taxon_id = as.character(taxon_id), 
                  authorship = gsub("\\(", "", authorship), 
                  authorship = gsub("\\)", "", authorship)) |> 
    dplyr::rename('vernacular_name' = vernacularName, 
                  'canonical_name' = canonicalName) |> #colnames()
    dplyr::select(dplyr::any_of(c("taxon_id", taxonomy_vars))) |> 
    dplyr::arrange(kingdom, phylum, class, order, family, genus, species) |> 
    suppressMessages() |> suppressWarnings()
  
  #-- Archive
  # syns = lapply(t_ids, function(x){
  #   rgbif::name_usage(key = x, data = "synonyms")$data
  # }) |>
  #   dplyr::bind_rows() |>
  #   dplyr::mutate(taxon_id = acceptedKey) |>
  #   tibble::tibble()
  
  return(syn_dat)
}


#' Query taxon ID, taxonomic information, and taxonomic synonyms from GBIF.
#' 
#' This function queries taxon ID, taxonomic information, and taxonomic synonyms 
#'     from the GBIF backbone taxonomies database.
#'     
#' @param spp_list A data frame containing valid scientific species names.
#' @param query_field The name of the variable with valid scientific names or 
#'     taxonomic ID's. The taxon ID variable must be labeled *taxon_id* and be
#'     valid GBIF taxon ID's from this function. Scientific name variables can 
#'     be labeled anything. Default is *scientific_name*.
#' @param correct Logical. If TRUE, known issues with taxon ID's and scientific 
#'     names are corrected. If FALSE, no corrections are made to the output. 
#'     Default is TRUE.
#'
#' @returns A [list()] of two objects. The first object is a [tibble::tibble()] 
#'     of the input data set with taxonomic hierarchies appended to the right of 
#'     the data set. The second object is a [tibble::tibble()] of synonyms.
#' @seealso [get_taxonomies()], [get_synonyms()]
#' 
#' @export
#'
#' @examples
#' library('psoSppEvals')
#' 
#' # Read example species data into R
#' data(sp_list_ex)
#' 
#' # Pull taxonomies and synonyms using scientific name
#' synonym_lst1 <- get_taxonomies_synonyms(sp_list_ex, 
#'                                         query_field = 'scientific_name')
#' # Pull taxonomies and synonyms using taxon ID
#' synonym_lst2 <- get_taxonomies_synonyms(synonym_lst1$species_list[, 1:3], 
#'                                         query_field = 'taxon_id')
get_taxonomies_synonyms <- function(spp_list, query_field = 'scientific_name',
                                    correct = TRUE) {
  # load('data/sp_list_ex.rda')
  # spp_list = sp_list_ex
  # query_field = 'scientific_name'; correct = TRUE
  # spp_list = synonym_lst1[, 1:3]
  # query_field = 'taxon_id'; correct = TRUE
  
  var_order = c("taxon_id", colnames(spp_list), taxonomy_vars)
  
  #-- Pull taxonomic hierarchies
  heirarchy = get_taxonomies(spp_list = spp_list, query_field = query_field,
                             correct = correct)
  
  #-- Pull taxonomic synonyms
  message("Pulling synonyms from the GBIG Backbone Taxonomy")
  syn_dat = get_synonyms(spp_list = heirarchy)
  # Summarize synonyms
  syn_sum = dplyr::summarise(syn_dat, 'syns' = dplyr::n(), .by = 'taxon_id')
  
  #-- Add summary to hierarchy data
  dat = dplyr::left_join(heirarchy, syn_sum, by = 'taxon_id') |>
    dplyr::mutate(syns = ifelse(is.na(syns), 0, syns)) |>
    dplyr::rename('synonyms' = syns) |> 
    dplyr::select(dplyr::any_of(var_order))
  
  #-- Return Data
  return(tibble::lst('species_list' = dat, 'synonyms' = syn_dat))
}


#' Correct known issues with taxon ID's and scientific names.
#' 
#' Documentation will be updated shortly.
#'
#' @param spp_list A data frame with taxon ID's from `get_taxonomies()`.
#' @param query_field Field holding scientific names
#' @param update_scientific_names Optional. TRUE/FALSE. Update query field scientific 
#'     names with corrected scientific names. Default is FALSE.
#'
#' @returns A [tibble::tibble()] with corrected taxon ID's and scientific names.
#' @seealso [get_taxonomies()]
#' @export
#' 
#' @examples
#' library(psoSppEvals)
#' 
#' spp_list = tibble::tibble(
#'    common_name = c("Western Toad", "Northern Leopard Frog", "Mountain Plover", 
#'                    "Snowy Plover", "American Goshawk", "Ferruginous Hawk", 
#'                    "Hopi Chipmunk", "Canada Lynx", "American Pika",
#'                    "Largemouth Bass", "Westslope Cutthroat Trout", 
#'                    "Vargo's Furcula", "Western Bumblebee", "Monarch"),
#'    scientific_name = c("Anaxyrus boreas", "Lithobates pipiens", 
#'                        "Anarhynchus montanus", "Anarhynchus nivosus", 
#'                        "Accipiter atricapillus", "Buteo regalis", 
#'                        "Neotamias rufus", "Lynx canadensis", "Ochotona princeps", 
#'                        "Micropterus nigricans", "Oncorhynchus lewisi", 
#'                        "Furcula vargoi", "Bombus occidentalis", 
#'                        "Danaus plexippus")
#'    ) |> 
#'    dplyr::mutate(
#'      taxon_id = taxize::get_gbifid(scientific_name, ask = FALSE, rows = 1, 
#'                                    messages = FALSE)) |> 
#'    dplyr::distinct()
#' spp_list_fix <- correct_taxon_ids(spp_list)
correct_taxon_ids <- function(spp_list, query_field = "scientific_name", 
                              update_scientific_names = FALSE){
  # Read corrected names data frame
  dat = psoSppEvals::name_corrections
  
  # Match scientific names
  spp_list_sci_names = dplyr::pull(spp_list, query_field)
  mat_nam = match(spp_list_sci_names, dat$errored_name)
  
  # Correct taxon ID's
  spp_list$taxon_id[!is.na(mat_nam)] = dat$taxon_id[mat_nam[!is.na(mat_nam)]]
  
  if(update_scientific_names){
    # Correct scientific names
    cor_sci_names = spp_list_sci_names
    cor_sci_names[!is.na(mat_nam)] = dat$corrected_name[mat_nam[!is.na(mat_nam)]]
    spp_list[, query_field] = cor_sci_names
  }
  
  # Return data
  return(spp_list)
}


