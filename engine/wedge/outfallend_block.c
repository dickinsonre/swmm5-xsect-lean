    // --- the outfall end of a conduit holds water set by the
    //     outfall's imposed depth, which no node's continuity covers; book
    //     its change as flow through the outfall
    if ( RouteModel == DW )
    {
        static double* a2Old = NULL;
        int j;
        if ( a2Old == NULL )
        {
            a2Old = (double *) calloc(Nobjects[LINK], sizeof(double));
            for ( j = 0; j < Nobjects[LINK]; j++ ) a2Old[j] = -1.0;
        }
        for ( j = 0; j < Nobjects[LINK]; j++ )
        {
            int n2 = Link[j].node2, k = Link[j].subIndex;
            double y2, a2, dVo;
            if ( Link[j].type != CONDUIT || Node[n2].type != OUTFALL ) continue;
            y2 = Node[n2].newDepth - Link[j].offset2;
            y2 = MAX(y2, 0.0);
            if ( SurchargeMethod != SLOT ) y2 = MIN(y2, Link[j].xsect.yFull);
            a2 = xsect_getAofY(&Link[j].xsect, MIN(y2, Link[j].xsect.yFull));
            if ( a2Old[j] >= 0.0 )
            {
                dVo = 0.5 * (a2 - a2Old[j]) * link_getLength(j) * Conduit[k].barrels;
                if ( dVo < 0.0 ) massbal_addOutflowFlow(-dVo / tStep, FALSE);
                else massbal_addInflowFlow(EXTERNAL_INFLOW, dVo / tStep);
            }
            a2Old[j] = a2;
        }
    }
