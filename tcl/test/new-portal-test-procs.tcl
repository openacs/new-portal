# packages/new-portal/tcl/test/new-portal-test-procs.tcl
ad_library {
    Tests for portals
}

aa_register_case -cats {api smoke production_safe} -procs {
    callback::search::datasource::impl::portal_datasource
} portal_search_optional_static_portlet {
    Portal search works without static-portlet and continues to extract
    static portlet content when the package is installed.
} {
    aa_stub apm_package_installed_p {return 0}
    aa_stub db_foreach {
        error "Portal search must not query static-portlet tables when it is absent"
    }
    set datasource [lindex [callback -impl portal_datasource search::datasource -object_id 0] 0]
    aa_unstub db_foreach
    aa_unstub apm_package_installed_p
    aa_equals "Object ID is preserved without static-portlet" [dict get $datasource object_id] 0
    aa_equals "Content is empty without static-portlet" [dict get $datasource content] ""
    aa_equals "Storage type is text" [dict get $datasource storage_type] text
    aa_equals "MIME type is plain text" [dict get $datasource mime] text/plain

    aa_stub apm_package_installed_p {return 1}
    aa_stub db_foreach {
        if {$statement_name ne "all_static_portlets"} {error "Unexpected query $statement_name"}
        upvar 1 body body
        set body {<p>Static portlet content</p>}
        uplevel 1 [lindex $args 0]
    }
    set datasource [lindex [callback -impl portal_datasource search::datasource -object_id 0] 0]
    aa_unstub db_foreach
    aa_unstub apm_package_installed_p
    aa_equals "Static portlet content is extracted when installed" \
        [string trim [dict get $datasource content]] "Static portlet content"
}

aa_register_case -cats api -procs {
    portal::create
    portal::delete
    portal::page_create
    portal::page_delete
    portal::page_count
    portal::get_page_id
    portal::get_page_pretty_name
    portal::set_page_pretty_name
    portal::first_page_p
    portal::exists_p
    portal::list_pages_tcl_list
    portal::get_portal_template_id
} create_portal_from_template {
    Create and delete a portal from a template
} {
    aa_run_with_teardown -rollback -test_code {
        #
        # Create a test user
        #
        array set test_user [acs::test::user::create]
        #
        # Create template portal for user
        #
        set template_id [portal::create $test_user(user_id)]
        set page1 [portal::get_page_id -portal_id $template_id]
        aa_true "Portal exists" [portal::exists_p $template_id]
        #
        # Create more pages
        #
        set page2 [portal::page_create \
                        -pretty_name "Page 2" \
                        -portal_id $template_id]
        set page3 [portal::page_create \
                        -pretty_name "Page 3" \
                        -portal_id $template_id]
        #
        # Create another page, to be deleted
        #
        set page_to_delete [portal::page_create \
            -pretty_name "Page to delete" \
            -portal_id $template_id]
        #
        # Check number of pages
        #
        aa_equals "Number of pages in portal before deletion" \
            [portal::page_count -portal_id $template_id] "4"
        #
        # Check page_id list
        #
        set page_ids [lsort [list $page1 $page2 $page3 $page_to_delete]]
        set retrieved_page_ids [lsort [portal::list_pages_tcl_list \
                                            -portal_id $template_id]]
        aa_equals "Check page_ids in portal before deletion" \
            "$retrieved_page_ids" "$page_ids"
        #
        # Get page_id from a portal page
        #
        aa_equals "ID of a portal page by name" \
            [portal::get_page_id -portal_id $template_id \
                -page_name "Page to delete"] "$page_to_delete"
        #
        # Get pretty_name from a portal page
        #
        aa_equals "Name of a portal by portal_id" \
            [portal::get_page_pretty_name -page_id $page_to_delete] \
            "Page to delete"
        #
        # Change pretty_name from a portal page
        #
        set new_pretty_name "New pretty name"
        portal::set_page_pretty_name \
            -page_id $page_to_delete \
            -pretty_name $new_pretty_name
        aa_equals "Name of a portal after change" \
            [portal::get_page_pretty_name -page_id $page_to_delete] \
            "$new_pretty_name"
        #
        # Check for first page in portal
        #
        aa_true "Check for first page in portal" \
            [portal::first_page_p \
                -portal_id $template_id \
                -page_id $page1]
        #
        # Delete the portal page
        #
        portal::page_delete -page_id $page_to_delete
        aa_equals "Number of pages in portal after deletion" \
            [portal::page_count -portal_id $template_id] "3"

        #
        # Create another user and a portal based on the template
        #
        array set test_user_2 [acs::test::user::create]
        set portal_id_2 [portal::create \
                            -template_id $template_id $test_user_2(user_id)]
        #
        # Check the template_id of this new portal
        #
        aa_equals "ID of the portal template of the new portal" \
            [portal::get_portal_template_id $portal_id_2] "$template_id"
        #
        # Make sure the pages exist and are in the same order
        #
        set correct_page_count [db_string count_correct_pages "
            select count(*)
              from portal_pages p1, portal_pages p2
             where p1.portal_id = :template_id
               and p2.portal_id = :portal_id_2
               and p1.pretty_name = p2.pretty_name
        "]
        aa_equals "Pages in correct order" "$correct_page_count" "3"
        #
        # Delete portal
        #
        portal::delete $portal_id_2
        aa_false "Portal exists after deletion" [portal::exists_p $portal_id_2]
    }
}

# Local variables:
#    mode: tcl
#    tcl-indent-level: 4
#    indent-tabs-mode: nil
# End:
